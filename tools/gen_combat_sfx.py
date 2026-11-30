# -*- coding: utf-8 -*-
"""Procedural combat SFX (war / battlefield tone). Mono 16-bit 44100Hz.

Mortar keeps its existing character; only post-gain is applied on write.
"""
from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np

ROOT = Path(r"c:\Users\chw3021\survivor-arena\assets\sfx")
SR = 44100
# Mortar: volume only (keep synth character). ~0.5-0.65 of prior peak.
MORTAR_GAIN = 0.55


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
	"""Battlefield mag/bolt sequence: heavy clacks, not cartoon clicks."""
	seed_base = abs(hash(style)) % (2**31)
	rng = np.random.default_rng(seed_base)
	times = {
		"pistol": [0.0, 0.16, 0.36],
		"shotgun": [0.0, 0.2, 0.4, 0.58],
		"rifle": [0.0, 0.14, 0.32, 0.5],
		"heavy": [0.0, 0.18, 0.38, 0.58, 0.78],
		"energy": [0.0, 0.22, 0.48],
		"flame": [0.0, 0.18, 0.42],
		"default": [0.0, 0.16, 0.38],
	}.get(style if style in ("pistol", "shotgun", "rifle", "heavy", "energy", "flame") else "default", [0.0, 0.16, 0.38])
	bright = {"pistol": 0.95, "shotgun": 1.2, "rifle": 1.05, "heavy": 1.35, "energy": 0.75, "flame": 0.9}.get(style, 1.0)
	acc = np.zeros(1)
	for i, tm in enumerate(times):
		dur = 0.032 + 0.012 * (i % 3)
		c = _metal_clack(dur, bright * (0.85 + 0.08 * (i % 4)), seed_base + i * 17)
		acc = _place(acc, c, tm)
		if style in ("shotgun", "heavy", "rifle") and i == 1:
			acc = _place(acc, _scrape(0.09, 0.28 * bright, seed_base + 99), tm + 0.02)
	n = len(acc)
	t = np.arange(n) / SR
	# Low metallic bed under the sequence.
	thud = np.sin(2 * math.pi * 78.0 * t) * env(n, 0.01, 0.08, 0.15, 0.4) * 0.22
	acc += thud
	if style == "energy":
		# Harsh charge bed (noise + mains growl), no melodic chirp.
		hiss = _one_pole_hp(rng.standard_normal(n), 2200.0) * env(n, 0.02, 0.12, 0.35, 0.2) * 0.18
		growl = np.tanh(np.sin(2 * math.pi * 55.0 * t) * 2.5) * env(n, 0.03, 0.15, 0.4, 0.2) * 0.2
		acc += hiss + growl
	if style == "flame":
		hiss = _one_pole_lp(_one_pole_hp(rng.standard_normal(n), 400.0), 3500.0)
		acc += hiss * env(n, 0.05, 0.1, 0.4, 0.25) * 0.22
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
	"""Artillery inbound: dark Doppler whoosh + air rush + distant fall thud. No melodic whistle."""
	rng = np.random.default_rng(404)
	dur = 1.35
	n = int(dur * SR)
	t = np.arange(n) / SR
	raw = rng.standard_normal(n)
	flutter = 1.0 + 0.18 * np.sin(2 * math.pi * (7.0 + 4.0 * t) * t)
	amp = env(n, 0.12, 0.35, 0.85, 0.28) * flutter
	rumble = _one_pole_lp(raw, 140.0) * 1.1
	sub = _one_pole_lp(raw, 60.0) * 0.85
	whoosh = _one_pole_hp(_one_pole_lp(raw * 1.4, 1100.0), 90.0) * 0.55
	bright = _one_pole_hp(raw, 900.0) * 0.22
	dark_w = np.linspace(0.45, 1.15, n)
	bright_w = np.linspace(0.85, 0.02, n)
	air = (rumble * dark_w + sub * dark_w + whoosh + bright * bright_w) * amp
	mod = np.cumsum(rng.standard_normal(n) * 0.004)
	grit = np.tanh(_one_pole_lp(raw, 700.0) * (1.2 + 0.8 * np.sin(2 * math.pi * 32 * t + mod))) * 0.28
	grit *= amp
	impact_at = 0.88
	i0 = int(impact_at * SR)
	thump_n = n - i0
	tt = np.arange(thump_n) / SR
	boom = np.sin(2 * math.pi * 42.0 * tt) * np.exp(-tt * 14.0) * 1.15
	boom += np.sin(2 * math.pi * 24.0 * tt) * np.exp(-tt * 9.0) * 0.9
	boom += _one_pole_lp(rng.standard_normal(thump_n), 200.0) * np.exp(-tt * 16.0) * 0.7
	boom = np.tanh(boom * 1.8)
	swell = np.sin(2 * math.pi * 28.0 * t) * env(n, 0.35, 0.5, 0.25, 0.12) * 0.38
	out = air + grit + swell
	out[i0:] += boom
	out = np.tanh(out * 1.25)
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.95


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
	write_wav(ROOT / "shot_taser.wav", electric_crackle(0.28))
	write_wav(ROOT / "shot_emp.wav", electric_crackle(0.35))
	# Explosions
	write_wav(ROOT / "explosion.wav", explosion_boom(0.55, 1.0, 777))
	write_wav(ROOT / "support_bomb.wav", support_bomb())
	write_wav(ROOT / "support_mine.wav", support_mine())
	# Mortar: same synth, volume-only scale
	write_wav(ROOT / "support_mortar.wav", mortar_incoming(), gain=MORTAR_GAIN)
	# Electric (already war crackle)
	write_wav(ROOT / "electric.wav", electric_crackle(0.5))
	print("done combat sfx (mortar gain=%.2f)" % MORTAR_GAIN)


if __name__ == "__main__":
	main()
