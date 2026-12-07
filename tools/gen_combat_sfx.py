# -*- coding: utf-8 -*-
"""Procedural combat SFX (war / battlefield tone). Mono 16-bit 44100Hz.

Mortar is a short muffled thud. Laser rifle is a dull charge loop plus a low cannon shot.
"""
from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1] / "assets" / "sfx"
SR = 44100
# Mortar sample is already a quiet thud. Gain stays at 1.
MORTAR_GAIN = 1.0


def write_wav(path: Path, samples: np.ndarray, gain: float = 1.0) -> None:
	samples = np.asarray(samples, dtype=np.float64) * float(gain)
	samples = np.clip(samples, -1.0, 1.0)
	pcm = (samples * 32767.0).astype(np.int16)
	path.parent.mkdir(parents=True, exist_ok=True)
	with wave.open(str(path), "wb") as w:
		w.setnchannels(1)
		w.setsampwidth(2)
		w.setframerate(SR)
		w.writeframes(pcm.tobytes())
	print("wrote", path, "sec=%.2f" % (len(samples) / SR))


def env(n: int, a: float, d: float, s: float, r: float) -> np.ndarray:
	a_n = max(1, int(a * SR))
	d_n = max(1, int(d * SR))
	r_n = max(1, int(r * SR))
	s_n = max(0, n - a_n - d_n - r_n)
	parts = [
		np.linspace(0.0, 1.0, a_n, endpoint=False),
		np.linspace(1.0, s, d_n, endpoint=False),
		np.full(s_n, s, dtype=np.float64),
		np.linspace(s, 0.0, r_n, endpoint=True),
	]
	e = np.concatenate(parts)
	if len(e) < n:
		e = np.pad(e, (0, n - len(e)))
	return e[:n]


def _one_pole_lp(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
	a = math.exp(-2.0 * math.pi * cutoff_hz / SR)
	y = np.empty_like(x)
	acc = 0.0
	b = 1.0 - a
	for i, v in enumerate(x):
		acc = a * acc + b * v
		y[i] = acc
	return y


def _one_pole_hp(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
	return x - _one_pole_lp(x, cutoff_hz)


def _norm(x: np.ndarray, peak: float = 0.92) -> np.ndarray:
	m = float(np.max(np.abs(x))) + 1e-9
	return x / m * peak


def _place(acc: np.ndarray, chunk: np.ndarray, t0: float) -> np.ndarray:
	i0 = int(t0 * SR)
	need = i0 + len(chunk)
	if need > len(acc):
		acc = np.pad(acc, (0, need - len(acc)))
	acc[i0 : i0 + len(chunk)] += chunk
	return acc


# --- mechanical reload (metal clack / bolt / mag) -------------------------


def _metal_clack(dur: float = 0.04, bright: float = 1.0, seed: int = 0) -> np.ndarray:
	"""Short iron clack: noise transient + low metallic body. No melodic chirp."""
	rng = np.random.default_rng(seed)
	n = max(8, int(dur * SR))
	t = np.arange(n) / SR
	snap = rng.standard_normal(n)
	edge = _one_pole_hp(snap, 1800.0) * 0.9
	mid = _one_pole_hp(_one_pole_lp(snap, 3200.0), 400.0) * 0.55
	# Brief low ring (damped, not a cute beep).
	ring_f = 280.0 + (seed % 7) * 35.0
	ring = np.sin(2 * math.pi * ring_f * t) * np.exp(-t * 55.0) * 0.35
	thud = np.sin(2 * math.pi * (70.0 + (seed % 5) * 8.0) * t) * np.exp(-t * 40.0) * 0.55
	body = (edge + mid + ring + thud) * env(n, 0.0004, 0.006, 0.12, max(0.01, dur - 0.012))
	return np.tanh(body * 1.8 * bright)


def _scrape(dur: float = 0.1, vol: float = 0.35, seed: int = 1) -> np.ndarray:
	rng = np.random.default_rng(seed)
	n = max(8, int(dur * SR))
	raw = rng.standard_normal(n)
	grit = _one_pole_hp(_one_pole_lp(raw, 2800.0), 250.0)
	return grit * env(n, 0.01, 0.04, 0.45, max(0.02, dur - 0.06)) * vol


def mechanical_reload(style: str = "rifle") -> np.ndarray:
	"""Mag-out / mag-in / bolt-back / bolt-forward. Plain mechanical, not click spam."""
	seed_base = abs(hash("reload_" + style)) % (2**31)
	rng = np.random.default_rng(seed_base)
	bright = {"pistol": 0.9, "shotgun": 1.15, "rifle": 1.0, "heavy": 1.25, "energy": 0.7, "flame": 0.85}.get(style, 1.0)
	acc = np.zeros(1)

	def mag_out(t0: float) -> None:
		nonlocal acc
		# Release latch + plastic/metal scrape as mag drops.
		acc = _place(acc, _metal_clack(0.028, 0.7 * bright, seed_base + 1), t0)
		acc = _place(acc, _scrape(0.11, 0.38 * bright, seed_base + 2), t0 + 0.02)
		acc = _place(acc, _metal_clack(0.035, 0.55 * bright, seed_base + 3), t0 + 0.12)

	def mag_in(t0: float) -> None:
		nonlocal acc
		# Mag seat scrape then hard lock clack.
		acc = _place(acc, _scrape(0.09, 0.42 * bright, seed_base + 11), t0)
		acc = _place(acc, _metal_clack(0.045, 1.15 * bright, seed_base + 12), t0 + 0.08)
		thud_n = int(0.06 * SR)
		tt = np.arange(thud_n) / SR
		thud = np.sin(2 * math.pi * 62.0 * tt) * np.exp(-tt * 38.0) * 0.55 * bright
		acc = _place(acc, thud, t0 + 0.09)

	def bolt_cycle(t0: float, heavy: bool = False) -> None:
		nonlocal acc
		# Pull back (longer scrape) then slam forward.
		pull = 0.14 if heavy else 0.11
		acc = _place(acc, _scrape(pull, 0.48 * bright, seed_base + 21), t0)
		acc = _place(acc, _metal_clack(0.04, 0.85 * bright, seed_base + 22), t0 + 0.02)
		fwd = t0 + pull + 0.02
		acc = _place(acc, _metal_clack(0.05, 1.25 * bright, seed_base + 23), fwd)
		acc = _place(acc, _scrape(0.04, 0.22 * bright, seed_base + 24), fwd + 0.01)

	if style == "pistol":
		mag_out(0.0)
		mag_in(0.28)
		bolt_cycle(0.52, False)
	elif style == "shotgun":
		# Pump: back then forward (no mag).
		acc = _place(acc, _scrape(0.12, 0.55 * bright, seed_base + 31), 0.0)
		acc = _place(acc, _metal_clack(0.04, 1.1 * bright, seed_base + 32), 0.04)
		acc = _place(acc, _scrape(0.1, 0.5 * bright, seed_base + 33), 0.22)
		acc = _place(acc, _metal_clack(0.05, 1.3 * bright, seed_base + 34), 0.3)
		acc = _place(acc, _metal_clack(0.035, 0.9 * bright, seed_base + 35), 0.48)
	elif style == "heavy":
		mag_out(0.0)
		mag_in(0.34)
		bolt_cycle(0.62, True)
	elif style == "energy":
		# Capsule seat + charge latch (no cute chirp).
		acc = _place(acc, _scrape(0.1, 0.3 * bright, seed_base + 41), 0.0)
		acc = _place(acc, _metal_clack(0.04, 0.8 * bright, seed_base + 42), 0.1)
		acc = _place(acc, _metal_clack(0.05, 1.0 * bright, seed_base + 43), 0.34)
		n_tmp = int(0.55 * SR)
		hiss = _one_pole_hp(rng.standard_normal(n_tmp), 2000.0) * env(n_tmp, 0.02, 0.12, 0.35, 0.2) * 0.16
		growl = np.tanh(np.sin(2 * math.pi * 48.0 * np.arange(n_tmp) / SR) * 2.2) * env(n_tmp, 0.03, 0.15, 0.35, 0.18) * 0.18
		acc = _place(acc, hiss + growl, 0.0)
	elif style == "flame":
		mag_out(0.0)
		mag_in(0.3)
		acc = _place(acc, _metal_clack(0.04, 0.9 * bright, seed_base + 51), 0.55)
		n_tmp = int(0.5 * SR)
		hiss = _one_pole_lp(_one_pole_hp(rng.standard_normal(n_tmp), 350.0), 3200.0)
		acc = _place(acc, hiss * env(n_tmp, 0.04, 0.1, 0.35, 0.2) * 0.2, 0.05)
	else:
		# rifle / default
		mag_out(0.0)
		mag_in(0.3)
		bolt_cycle(0.58, False)

	n = len(acc)
	if n < 8:
		return _norm(acc, 0.9)
	t = np.arange(n) / SR
	bed = np.sin(2 * math.pi * 70.0 * t) * env(n, 0.01, 0.08, 0.12, 0.45) * 0.12
	acc += bed
	return _norm(acc, 0.9)


# --- gun reports ---------------------------------------------------------


def gun_report(
	dur: float = 0.14,
	body_f0: float = 180.0,
	body_f1: float = 48.0,
	crack_hi: float = 2800.0,
	boom: float = 0.85,
	tail: float = 0.35,
	room: float = 0.1,
	seed: int = 42,
) -> np.ndarray:
	"""Real-ish report: sharp transient + mid body + short noise tail."""
	rng = np.random.default_rng(seed)
	n = int(dur * SR)
	t = np.arange(n) / SR
	# Transient crack (noise-led).
	crack_n = max(8, int(0.018 * SR))
	crack = _one_pole_hp(rng.standard_normal(crack_n), crack_hi) * env(crack_n, 0.0, 0.003, 0.08, 0.012)
	crack = np.tanh(crack * 3.2)
	# Mid grit body.
	mid = _one_pole_hp(_one_pole_lp(rng.standard_normal(n), 4500.0), 350.0)
	mid *= env(n, 0.0, 0.02, 0.18, max(0.04, dur - 0.05)) * 0.55
	# Low boom sweep (sine body, short).
	f = body_f0 + (body_f1 - body_f0) * (t / max(t[-1], 1e-9)) ** 1.7
	phase = np.cumsum(f) / SR * 2.0 * math.pi
	body = np.sin(phase) * env(n, 0.0, 0.025, 0.2, max(0.05, dur - 0.06)) * boom
	# Noise tail / debris air.
	noise_tail = _one_pole_lp(rng.standard_normal(n), 1800.0) * env(n, 0.01, 0.04, 0.25, max(0.05, dur - 0.08)) * tail
	out = body + mid + noise_tail
	out[:crack_n] += crack * 1.1
	# Tiny early reflection (room).
	if room > 0.0:
		d = int(0.014 * SR)
		echo = np.zeros_like(out)
		echo[d:] = out[:-d] * room
		out = out + _one_pole_lp(echo, 3500.0)
	return _norm(np.tanh(out * 1.35), 0.92)


def shot_pistol() -> np.ndarray:
	return gun_report(0.11, 160, 48, 3000, 0.8, 0.28, 0.07, 101)


def shot_shotgun() -> np.ndarray:
	# Boomier body, longer pellet spray.
	base = gun_report(0.28, 120, 28, 1600, 1.05, 0.55, 0.14, 202)
	rng = np.random.default_rng(203)
	n = len(base)
	pellets = _one_pole_hp(rng.standard_normal(n), 1200.0) * env(n, 0.0, 0.03, 0.35, 0.18) * 0.45
	return _norm(base + pellets, 0.94)


def shot_assault() -> np.ndarray:
	return gun_report(0.08, 210, 65, 2400, 0.75, 0.22, 0.05, 303)


def shot_sniper() -> np.ndarray:
	# Louder crack + longer body / echo.
	base = gun_report(0.36, 150, 32, 2200, 1.1, 0.5, 0.18, 404)
	rng = np.random.default_rng(405)
	n = len(base)
	t = np.arange(n) / SR
	crack2 = _one_pole_hp(rng.standard_normal(n), 3500.0) * np.exp(-t * 28.0) * 0.35
	return _norm(base + crack2, 0.95)


def shot_mg() -> np.ndarray:
	return gun_report(0.055, 190, 55, 2000, 0.85, 0.18, 0.04, 505)


def shot_flame() -> np.ndarray:
	"""Fuel roar / whoosh — no beep."""
	rng = np.random.default_rng(606)
	dur = 0.22
	n = int(dur * SR)
	t = np.arange(n) / SR
	roar = _one_pole_lp(rng.standard_normal(n), 1400.0)
	roar = _one_pole_hp(roar, 70.0) * env(n, 0.02, 0.06, 0.55, 0.1) * 0.85
	flutter = np.sin(2 * math.pi * (42.0 + 18.0 * np.sin(2 * math.pi * 9.0 * t)) * t)
	flutter = _one_pole_lp(flutter, 600.0) * env(n, 0.03, 0.08, 0.45, 0.08) * 0.28
	spit = _one_pole_hp(rng.standard_normal(n), 2200.0) * env(n, 0.0, 0.02, 0.12, 0.08) * 0.35
	return _norm(np.tanh((roar + flutter + spit) * 1.4), 0.9)


def gunshot() -> np.ndarray:
	# Generic fallback: mid assault-ish report.
	return gun_report(0.13, 200, 55, 2600, 0.88, 0.32, 0.09, 7)


# --- explosions ----------------------------------------------------------


def explosion_boom(dur: float = 0.55, depth: float = 1.0, seed: int = 777) -> np.ndarray:
	"""Deep boom + crack + debris rumble. Not a cute pop."""
	rng = np.random.default_rng(seed)
	n = int(dur * SR)
	t = np.arange(n) / SR
	# Sub boom
	boom = np.sin(2 * math.pi * 38.0 * t) * np.exp(-t * 7.0) * 1.2 * depth
	boom += np.sin(2 * math.pi * 22.0 * t) * np.exp(-t * 5.5) * 0.9 * depth
	boom += np.sin(2 * math.pi * 55.0 * t) * np.exp(-t * 12.0) * 0.45
	# Mid crack
	crack_n = min(n, int(0.08 * SR))
	crack = _one_pole_hp(rng.standard_normal(crack_n), 900.0)
	crack = np.tanh(crack * 2.8) * env(crack_n, 0.0, 0.008, 0.2, 0.05)
	# Debris rumble / grit tail
	rumble = _one_pole_lp(rng.standard_normal(n), 380.0) * env(n, 0.0, 0.06, 0.4, 0.35) * 0.7
	mid = _one_pole_hp(_one_pole_lp(rng.standard_normal(n), 2200.0), 180.0)
	mid *= env(n, 0.0, 0.04, 0.3, 0.25) * 0.45
	out = boom + rumble + mid
	out[:crack_n] += crack * 0.95
	# Soft room smear
	d = int(0.022 * SR)
	echo = np.zeros_like(out)
	echo[d:] = out[:-d] * 0.22
	out = out + _one_pole_lp(echo, 1200.0)
	return _norm(np.tanh(out * 1.2), 0.94)


def support_bomb() -> np.ndarray:
	return explosion_boom(0.5, 1.05, 888)


def support_mine() -> np.ndarray:
	# Slightly tighter / snappier than bomb.
	return explosion_boom(0.38, 0.9, 999)


# --- mortar (character unchanged; gain applied in main) ------------------


def mortar_incoming() -> np.ndarray:
	"""One muffled shell thud. Short, low, no whoosh stack."""
	rng = np.random.default_rng(404)
	dur = 0.32
	n = int(dur * SR)
	t = np.arange(n) / SR
	thud = np.sin(2 * math.pi * 46.0 * t) * np.exp(-t * 16.0)
	thud += np.sin(2 * math.pi * 28.0 * t) * np.exp(-t * 10.0) * 0.7
	body = _one_pole_lp(rng.standard_normal(n), 240.0) * np.exp(-t * 14.0) * 0.22
	out = np.tanh((thud + body) * 1.15)
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.4


def charge_laser_loop() -> np.ndarray:
	"""Dull laser-bazooka spool. Loop ends on a zero crossing so pitch can rise over it."""
	dur = 0.25
	n = int(dur * SR)
	t = np.arange(n) / SR
	# 96 Hz * 0.25s = 24 cycles, so the loop point does not click.
	tone = np.sin(2 * math.pi * 96.0 * t) * 0.55
	tone += np.sin(2 * math.pi * 48.0 * t) * 0.28
	tone += np.sin(2 * math.pi * 192.0 * t) * 0.08
	rng = np.random.default_rng(2201)
	grit = _one_pole_lp(rng.standard_normal(n), 420.0)
	grit *= np.sin(np.pi * np.arange(n) / max(1, n - 1)) * 0.16
	pulse = 0.84 + 0.16 * np.cos(2 * math.pi * t / dur)
	out = tone * pulse + grit
	out[0] = 0.0
	out[-1] = 0.0
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.58


def shot_laser_bazooka() -> np.ndarray:
	"""Dull charged laser cannon: low thump and a short downward body. Almost no treble."""
	rng = np.random.default_rng(3301)
	dur = 0.36
	n = int(dur * SR)
	t = np.arange(n) / SR
	f = 110.0 + (38.0 - 110.0) * np.power(t / dur, 0.7)
	phase = np.cumsum(f) / SR * 2.0 * math.pi
	body = np.sin(phase) * np.exp(-t * 8.0) * 0.85
	sub = np.sin(2 * math.pi * 46.0 * t) * np.exp(-t * 11.0) * 0.95
	sub += np.sin(2 * math.pi * 28.0 * t) * np.exp(-t * 7.5) * 0.55
	air = _one_pole_lp(rng.standard_normal(n), 520.0) * np.exp(-t * 12.0) * 0.18
	out = np.tanh((body + sub + air) * 1.2)
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.76


def shot_emp_dull() -> np.ndarray:
	"""EMP launcher cough: short low thump, no spark."""
	rng = np.random.default_rng(4402)
	dur = 0.22
	n = int(dur * SR)
	t = np.arange(n) / SR
	thud = np.sin(2 * math.pi * 62.0 * t) * np.exp(-t * 18.0)
	thud += np.sin(2 * math.pi * 34.0 * t) * np.exp(-t * 12.0) * 0.75
	air = _one_pole_lp(rng.standard_normal(n), 480.0) * np.exp(-t * 16.0) * 0.2
	out = np.tanh((thud + air) * 1.25)
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.58


def emp_blast_dull() -> np.ndarray:
	"""EMP orb blast: low boom plus a few short arcs. Not a long crackle."""
	rng = np.random.default_rng(4403)
	dur = 0.46
	n = int(dur * SR)
	t = np.arange(n) / SR
	boom = np.sin(2 * math.pi * 42.0 * t) * np.exp(-t * 9.0)
	boom += np.sin(2 * math.pi * 26.0 * t) * np.exp(-t * 6.5) * 0.7
	# Discharge buzz, dies with the boom.
	buzz = np.tanh(np.sin(2 * math.pi * 90.0 * t) * 2.4) * np.exp(-t * 14.0) * 0.22
	out = boom + buzz
	# Three short arcs over the thud, band-limited so it stays a spark not a hiss wall.
	for i, at in enumerate((0.0, 0.045, 0.11)):
		bn = int((0.035 + i * 0.012) * SR)
		i0 = int(at * SR)
		if i0 + bn > n:
			bn = n - i0
		raw = rng.standard_normal(bn)
		arc = _one_pole_lp(_one_pole_hp(raw, 700.0), 2400.0)
		arc = np.tanh(arc * 2.6) * env(bn, 0.0004, 0.004, 0.2, max(0.01, bn / SR - 0.008))
		out[i0 : i0 + bn] += arc * (0.55 - i * 0.12)
	body = _one_pole_lp(rng.standard_normal(n), 400.0) * np.exp(-t * 8.0) * 0.16
	out = np.tanh((out + body) * 1.2)
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.64


def support_laser_beam() -> np.ndarray:
	"""Orbit laser: capacitor snap + short HF sizzle. No melodic beep."""
	rng = np.random.default_rng(1204)
	dur = 0.28
	n = int(dur * SR)
	t = np.arange(n) / SR
	# Opening thump / capacitor dump
	thump = np.sin(2 * math.pi * 55.0 * t) * np.exp(-t * 28.0) * 0.85
	thump += np.sin(2 * math.pi * 28.0 * t) * np.exp(-t * 18.0) * 0.55
	snap_n = min(n, int(0.035 * SR))
	snap = np.tanh(_one_pole_hp(rng.standard_normal(snap_n), 1600.0) * 3.0) * env(snap_n, 0.0, 0.004, 0.12, 0.02)
	# Beam body: filtered noise bed, slight pitch drop
	hiss = _one_pole_hp(_one_pole_lp(rng.standard_normal(n), 4200.0), 900.0)
	hiss *= env(n, 0.01, 0.05, 0.45, 0.12) * 0.55
	# Harsh mid grit (not a tone sweep)
	grit = _one_pole_lp(rng.standard_normal(n), 1800.0) * env(n, 0.008, 0.04, 0.35, 0.1) * 0.28
	out = thump + hiss + grit
	out[:snap_n] += snap * 0.95
	return _norm(np.tanh(out * 1.35), 0.9)


def support_deploy_thunk() -> np.ndarray:
	"""Gear drop / plant: soft thud + short metal scrape. Plain."""
	rng = np.random.default_rng(1301)
	dur = 0.22
	n = int(dur * SR)
	t = np.arange(n) / SR
	thud = np.sin(2 * math.pi * 68.0 * t) * np.exp(-t * 22.0) * 0.9
	thud += np.sin(2 * math.pi * 36.0 * t) * np.exp(-t * 16.0) * 0.55
	clack = _metal_clack(0.04, 0.85, 44)
	scrap = _scrape(0.08, 0.32, 45)
	out = thud
	out = _place(out, clack, 0.02)
	out = _place(out, scrap, 0.04)
	dust = _one_pole_lp(rng.standard_normal(n), 500.0) * env(n, 0.0, 0.03, 0.25, 0.12) * 0.22
	out = out[:n] if len(out) >= n else np.pad(out, (0, n - len(out)))
	out += dust
	return _norm(np.tanh(out * 1.25), 0.88)


def dash_whoosh() -> np.ndarray:
	rng = np.random.default_rng(1402)
	dur = 0.18
	n = int(dur * SR)
	t = np.arange(n) / SR
	air = _one_pole_hp(_one_pole_lp(rng.standard_normal(n), 2800.0), 200.0)
	air *= env(n, 0.005, 0.04, 0.35, 0.08) * 0.75
	body = np.sin(2 * math.pi * (90.0 + 40.0 * (1.0 - t / dur)) * t) * env(n, 0.0, 0.03, 0.25, 0.08) * 0.35
	return _norm(air + body, 0.85)


def hurt_impact() -> np.ndarray:
	rng = np.random.default_rng(1503)
	dur = 0.2
	n = int(dur * SR)
	t = np.arange(n) / SR
	thump = np.sin(2 * math.pi * 70.0 * t) * np.exp(-t * 18.0) * 0.9
	thump += np.sin(2 * math.pi * 42.0 * t) * np.exp(-t * 14.0) * 0.5
	grit = _one_pole_lp(_one_pole_hp(rng.standard_normal(n), 300.0), 1800.0)
	grit *= env(n, 0.0, 0.03, 0.25, 0.1) * 0.4
	return _norm(thump + grit, 0.88)


def hit_tick() -> np.ndarray:
	rng = np.random.default_rng(1604)
	dur = 0.06
	n = int(dur * SR)
	t = np.arange(n) / SR
	tick = _one_pole_hp(rng.standard_normal(n), 1200.0) * env(n, 0.0, 0.008, 0.1, 0.03)
	body = np.sin(2 * math.pi * 180.0 * t) * np.exp(-t * 55.0) * 0.45
	return _norm(np.tanh(tick * 2.2 + body), 0.82)


def weapon_switch_clack() -> np.ndarray:
	"""Two plain metal seats, no musical arpeggio."""
	acc = np.zeros(1)
	acc = _place(acc, _metal_clack(0.035, 0.9, 71), 0.0)
	acc = _place(acc, _scrape(0.05, 0.25, 72), 0.03)
	acc = _place(acc, _metal_clack(0.04, 1.05, 73), 0.12)
	return _norm(acc, 0.85)


def pickup_clink() -> np.ndarray:
	"""Short metal pocket clink, not a chime ladder."""
	rng = np.random.default_rng(1705)
	acc = np.zeros(1)
	acc = _place(acc, _metal_clack(0.03, 0.75, 81), 0.0)
	acc = _place(acc, _metal_clack(0.025, 0.55, 82), 0.07)
	n = max(len(acc), int(0.18 * SR))
	if len(acc) < n:
		acc = np.pad(acc, (0, n - len(acc)))
	dust = _one_pole_hp(rng.standard_normal(n), 2500.0) * env(n, 0.0, 0.02, 0.1, 0.08) * 0.12
	return _norm(acc + dust, 0.8)


def electric_crackle(dur: float = 0.45) -> np.ndarray:
	"""Harsh HV arc: irregular noise crackles, HF sizzle, bass thump. No cute sine chirps."""
	rng = np.random.default_rng(911)
	n = int(dur * SR)
	t = np.arange(n) / SR
	out = np.zeros(n)
	t_cursor = 0.0
	burst_i = 0
	while t_cursor < dur - 0.02:
		bn = int((0.018 + rng.random() * 0.055) * SR)
		i0 = int(t_cursor * SR)
		if i0 + bn > n:
			bn = n - i0
		if bn < 8:
			break
		bt = np.arange(bn) / SR
		snap = rng.standard_normal(bn)
		snap = np.tanh(snap * (2.2 + 0.8 * rng.random()))
		sizzle = _one_pole_hp(snap, 2500.0) * 0.9
		carrier = _one_pole_lp(snap, 1800.0)
		mod_f = 90.0 + burst_i * 35.0 + rng.random() * 80.0
		grit = np.tanh(carrier * (1.5 + np.sin(2 * math.pi * mod_f * bt))) * 0.55
		thump = np.sin(2 * math.pi * (42.0 + rng.random() * 28.0) * bt) * np.exp(-bt * 45.0) * 1.05
		thump += np.sin(2 * math.pi * (22.0 + rng.random() * 10.0) * bt) * np.exp(-bt * 30.0) * 0.55
		burst = (snap * 0.4 + sizzle * 0.5 + grit + thump) * env(bn, 0.0005, 0.004, 0.2, max(0.008, bn / SR - 0.01))
		burst = np.tanh(burst * 2.0)
		out[i0 : i0 + bn] += burst
		t_cursor += 0.03 + rng.random() * 0.07
		burst_i += 1
	mains = np.sin(2 * math.pi * 50.0 * t) * 0.22 + np.sin(2 * math.pi * 100.0 * t) * 0.1
	mains = np.tanh(mains * 3.5) * 0.28
	hiss = _one_pole_hp(rng.standard_normal(n), 2800.0) * 0.14
	bed = (mains + hiss) * env(n, 0.008, 0.04, 0.55, 0.1)
	out += bed
	open_n = min(n, int(0.05 * SR))
	ot = np.arange(open_n) / SR
	open_burst = np.tanh(rng.standard_normal(open_n) * 3.2) * env(open_n, 0.0005, 0.003, 0.15, 0.03)
	open_burst += np.sin(2 * math.pi * 38.0 * ot) * np.exp(-ot * 40.0) * 0.8
	out[:open_n] += open_burst * 1.05
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.92


def main() -> None:
	np.random.seed(7)
	# Reloads
	write_wav(ROOT / "reload.wav", mechanical_reload("rifle"))
	write_wav(ROOT / "reload_pistol.wav", mechanical_reload("pistol"))
	write_wav(ROOT / "reload_shotgun.wav", mechanical_reload("shotgun"))
	write_wav(ROOT / "reload_rifle.wav", mechanical_reload("rifle"))
	write_wav(ROOT / "reload_heavy.wav", mechanical_reload("heavy"))
	write_wav(ROOT / "reload_energy.wav", mechanical_reload("energy"))
	write_wav(ROOT / "reload_flame.wav", mechanical_reload("flame"))
	# Gunshots
	write_wav(ROOT / "gunshot.wav", gunshot())
	write_wav(ROOT / "shot_pistol.wav", shot_pistol())
	write_wav(ROOT / "shot_shotgun.wav", shot_shotgun())
	write_wav(ROOT / "shot_assault.wav", shot_assault())
	write_wav(ROOT / "shot_sniper.wav", shot_sniper())
	write_wav(ROOT / "shot_mg.wav", shot_mg())
	write_wav(ROOT / "shot_flame.wav", shot_flame())
	write_wav(ROOT / "shot_taser.wav", shot_laser_bazooka())
	write_wav(ROOT / "charge_laser.wav", charge_laser_loop())
	write_wav(ROOT / "shot_emp.wav", electric_crackle(0.35))
	write_wav(ROOT / "emp_shot.wav", shot_emp_dull())
	write_wav(ROOT / "emp_blast.wav", emp_blast_dull())
	# Explosions
	write_wav(ROOT / "explosion.wav", explosion_boom(0.55, 1.0, 777))
	write_wav(ROOT / "support_bomb.wav", support_bomb())
	write_wav(ROOT / "support_mine.wav", support_mine())
	write_wav(ROOT / "support_mortar.wav", mortar_incoming(), gain=MORTAR_GAIN)
	# Orbit laser + deploy (were leftover cute beeps)
	write_wav(ROOT / "support_laser.wav", support_laser_beam())
	write_wav(ROOT / "support_deploy.wav", support_deploy_thunk())
	# Electric (already war crackle)
	write_wav(ROOT / "electric.wav", electric_crackle(0.5))
	# Plain combat UI leftovers
	write_wav(ROOT / "dash.wav", dash_whoosh())
	write_wav(ROOT / "hurt.wav", hurt_impact())
	write_wav(ROOT / "hit.wav", hit_tick())
	write_wav(ROOT / "weapon_switch.wav", weapon_switch_clack())
	write_wav(ROOT / "pickup.wav", pickup_clink())
	print("done combat sfx (mortar gain=%.2f)" % MORTAR_GAIN)


def _expect(name: str, samples: np.ndarray, max_sec: float, max_peak: float) -> None:
	sec = len(samples) / SR
	peak = float(np.max(np.abs(samples)))
	if sec > max_sec or peak > max_peak + 1e-6:
		raise SystemExit("%s out of range sec=%.3f peak=%.3f" % (name, sec, peak))
	print("check", name, "sec=%.3f" % sec, "peak=%.3f" % peak)


def write_focus() -> None:
	"""Rewrite only mortar, laser shot, and laser charge."""
	mortar = mortar_incoming()
	laser = shot_laser_bazooka()
	charge = charge_laser_loop()
	_expect("mortar", mortar, 0.4, 0.45)
	_expect("laser", laser, 0.45, 0.85)
	_expect("charge", charge, 0.3, 0.7)
	if abs(float(charge[0])) > 1e-6 or abs(float(charge[-1])) > 1e-6:
		raise SystemExit("charge loop endpoints are not silent")
	write_wav(ROOT / "support_mortar.wav", mortar, gain=MORTAR_GAIN)
	write_wav(ROOT / "shot_taser.wav", laser)
	write_wav(ROOT / "charge_laser.wav", charge)


def write_emp() -> None:
	"""Rewrite only the EMP launcher shot and blast."""
	shot = shot_emp_dull()
	blast = emp_blast_dull()
	_expect("emp_shot", shot, 0.3, 0.65)
	_expect("emp_blast", blast, 0.55, 0.7)
	write_wav(ROOT / "emp_shot.wav", shot)
	write_wav(ROOT / "emp_blast.wav", blast)


if __name__ == "__main__":
	main()
