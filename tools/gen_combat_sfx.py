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


def _time(duration: float) -> np.ndarray:
	return np.arange(round(duration * SR)) / SR


def _band(rng, t, low, high):
	"""Unit RMS noise with soft band limits. Frequencies are in Hz."""
	freq = np.fft.rfftfreq(len(t), 1 / SR)
	window = 1 / np.sqrt((1 + (low / np.maximum(1, freq)) ** 6) * (1 + (freq / high) ** 8))
	window[0] = 0
	x = np.fft.irfft(np.fft.rfft(rng.standard_normal(len(t))) * window, n=len(t))
	return x / max(1e-8, x.std())


def _sweep(t, start, end, tau):
	phase = end * t + (start - end) * tau * (1 - np.exp(-t / tau))
	return np.sin(2 * np.pi * phase)


def _finish(x, peak, room=0.0):
	# Staggered, damped early reflections. Leave headroom for overlapping voices.
	if room:
		reflection = _one_pole_lp(x, 2400)
		for delay, gain in [(0.024, .48), (.049, -.33), (.082, .26), (.141, .17)]:
			x = _place(x, reflection * room * gain, delay)
	x = _one_pole_hp(x, 32)
	x = _norm(np.tanh(x), peak)
	x[:22] *= np.linspace(0, 1, 22)
	x[-440:] *= np.linspace(1, 0, 440) ** 2
	return x


def _latch(rng, pitch=1.0):
	"""Spring, housing and short metallic resonances of a moving part."""
	t = _time(.095)
	strike = _band(rng, t, 1500, 7400) * np.exp(-t * 360)
	strike += .52 * _band(rng, t, 220, 1350) * np.exp(-t * 105)
	for hz, decay, level in [(265, 65, .62), (918, 65, .26), (2387, 78, .23), (3614, 100, .16)]:
		strike += level * np.sin(2 * np.pi * hz * pitch * t) * np.exp(-t * decay)
	return strike


def mechanical_reload(style):
	# The final bolt lock is triggered separately by the ammo timer.
	pitch, spacing, seed = {
		"pistol": (1.25, .22, 61), "rifle": (1., .31, 62), "heavy": (.67, .41, 63),
		"shotgun": (.84, .24, 64), "energy": (1.42, .27, 65), "flame": (.75, .29, 66),
	}[style]
	rng = np.random.default_rng(seed)
	x = .55 * _latch(rng, pitch)
	x = _place(x, .37 * _latch(rng, pitch * .73), .046)
	for i in range(3 if style == "shotgun" else 1):
		pos = spacing * (i + 1)
		t = _time(.135)
		slide = _band(rng, t, 600 * pitch, 4500) * np.sin(np.pi * t / .135)
		x = _place(x, .13 * slide, pos - .124)
		x = _place(x, .9 * _latch(rng, pitch * (1 + i * .085)), pos)
		x = _place(x, .35 * _latch(rng, pitch * 1.25), pos + .029)
	if style == "energy":
		t = _time(.38)
		x = _place(x, .25 * _sweep(t, 180, 940, .19) * np.sin(np.pi * t / .38) ** 2, spacing)
	if style == "flame":
		t = _time(.32)
		x = _place(x, .24 * _band(rng, t, 1250, 5400) * np.exp(-t * 9), spacing)
	if style == "heavy":
		for i in range(4):
			x = _place(x, .23 * _latch(rng, .78 + i * .08), spacing + .065 + i * .043)
	return _finish(x, .65, .28)


def gun_report(duration, body, crack, seed, room):
	"""Muzzle pop, pressure wave, gas tail and a distinct cycling action."""
	rng = np.random.default_rng(seed)
	t = _time(duration)
	x = .95 * _band(rng, t, 850, crack) * np.exp(-t * 158)
	x += .68 * _band(rng, t, 260, 2100) * np.exp(-t * 10 / duration)
	x += .59 * _band(rng, t, 75, 370) * np.exp(-t * 6 / duration)
	x += .69 * _sweep(t, body * 3, body, .009) * np.exp(-t * 9 / duration)
	x += .18 * _band(rng, t, 320, 1400) * np.exp(-t * 3.8 / duration)
	x = _place(x, .22 * _latch(rng, body / 135), .045)
	return _finish(x, .73, room)


def shot_pistol():
	rng = np.random.default_rng(102)
	x = gun_report(.19, 175, 6200, 102, .27)
	# Light slide return and two much quieter brass bounces.
	x = _place(x, .28 * _latch(rng, 1.38), .074)
	t = _time(.086)
	for delay, gain, freq in [(.162, .107, 2570), (.216, .054, 2820)]:
		ring = np.sin(2 * np.pi * freq * t) + .55 * np.sin(2 * np.pi * 1.62 * freq * t)
		x = _place(x, gain * ring * np.exp(-t * 68), delay)
	return _finish(x, .67)


def shot_sniper():
	rng = np.random.default_rng(104)
	x = gun_report(.56, 92, 7100, 104, .56)
	# Supersonic snap, followed by a diffuse return from the far side of the arena.
	t = _time(.036)
	snap = _band(rng, t, 1800, 8350) * np.exp(-t * 178)
	x = _place(.52 * snap, x, .013)
	t = _time(.735)
	tail = .24 * _band(rng, t, 150, 1250) + .095 * _band(rng, t, 1200, 4100)
	tail *= (1 - np.exp(-t * 60)) * np.exp(-t * 6.7)
	x = _place(x, tail, .093)
	x = _place(x, .16 * _one_pole_lp(x[:int(.14 * SR)], 1850), .226)
	return _finish(x, .72)


def shot_shotgun():
	rng = np.random.default_rng(212)
	x = gun_report(.49, 84, 4200, 112, .58)
	x = _place(x, .43 * _latch(rng, .78), .235)
	t = _time(.12)
	x = _place(x, .085 * _band(rng, t, 400, 4000) * np.sin(t * np.pi / .12), .24)
	return _finish(_place(x, .48 * _latch(rng, .93), .35), .76)


def shot_grenade():
	t = _time(.32)
	rng = np.random.default_rng(211)
	x = _band(rng, t, 130, 960) * np.exp(-t * 34)
	x += 1.2 * _sweep(t, 382, 79, .028) * np.exp(-t * 19)
	return _finish(_place(x, .41 * _latch(rng, .77), .02), .72, .4)


def shot_flame():
	t = _time(.22)
	rng = np.random.default_rng(572)
	x = _band(rng, t, 70, 410) + .3 * _band(rng, t, 450, 2800)
	return _finish(x * np.sin(t * np.pi / .22) ** 1.5, .52)


def explosion_boom(duration, seed):
	rng = np.random.default_rng(seed)
	t = _time(duration)
	x = 1.1 * _band(rng, t, 450, 4900) * np.exp(-t * 58)
	x += .94 * _band(rng, t, 90, 650) * np.exp(-t * 8 / duration)
	x += .84 * _sweep(t, 189, 46, .028) * np.exp(-t * 14)
	x += 1.24 * _band(rng, t, 40, 118) * np.exp(-t * 4.1 / duration)
	# The rumble outlasts the debris.
	for delay in rng.uniform(.064, duration * .58, 14):
		tick = _latch(rng, rng.uniform(.55, 1.5))
		x = _place(x, tick * rng.uniform(.05, .28) * np.exp(-delay * 4), delay)
	return _finish(x, .74, .62)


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


def hit_tick():
	t = _time(.085)
	x = _band(np.random.default_rng(75), t, 950, 3800) * np.exp(-t * 170)
	x += .87 * _sweep(t, 458, 138, .006) * np.exp(-t * 60)
	return _finish(x, .53)


def weapon_switch(rng):
	"""Release, passing gear at the HUD crossover (230 ms), then lock at 440 ms."""
	release = _one_pole_lp(_latch(rng, .77), 3000)
	lock = _one_pole_lp(_latch(rng, 1.04), 4100)
	air_rng = np.random.default_rng(1530)
	t = _time(.44)
	swish = .075 * _band(air_rng, t, 210, 1100) * np.exp(-((t - .216) / .088) ** 2)
	swish += .036 * _band(air_rng, t, 800, 3400) * np.exp(-((t - .246) / .057) ** 2)
	x = _place(swish, .31 * release, .004)
	x = _place(x, .17 * release, .402)
	t = _time(.132)
	seat = .35 * _sweep(t, 195, 90, .014) * np.exp(-t * 45)
	x = _place(x, seat, .438)
	x = _place(x, .57 * lock, .440)
	return _finish(x, .50)


def chime(notes, spacing, decay, peak, bright=.22):
	"""A struck glass tone with a short detuned overtone and a softer sustain."""
	x = np.zeros(1)
	t = _time(decay * 5)
	for i, midi in enumerate(notes):
		hz = 440 * 2 ** ((midi - 69) / 12)
		tone = np.sin(2 * np.pi * hz * t) * np.exp(-t / decay)
		tone += bright * np.sin(2 * np.pi * hz * 2.006 * t) * np.exp(-t * 2.5 / decay)
		tone += bright * .65 * np.sin(2 * np.pi * hz * 3.92 * t) * np.exp(-t * 6 / decay)
		tone *= 1 - np.exp(-t * 620)
		x = _place(x, tone * .72, i * spacing)
	return _finish(x, peak, .23 if decay > .06 else 0)


def reward_sounds():
	rng = np.random.default_rng(737)
	t = _time(.41)
	pull = .38 * _sweep(t, 140, 1170, .31) + .15 * _band(rng, t, 550, 3500)
	magnet = _finish(pull * np.sin(np.pi * t / .41) ** 2, .37)
	lid = .56 * _latch(rng, .66)
	lid = _place(lid, chime([62, 69, 74, 78], .055, .164, .47), .095)
	return {
		"pickup": chime([74, 81], .047, .069, .34),
		"xp": chime([79], 0, .032, .29, .14),
		"heal": chime([66, 69, 74], .075, .11, .37, .14),
		"chest": _finish(lid, .60, .18),
		"magnet": magnet,
		"level_up": chime([62, 66, 69, 76, 81], .078, .157, .45, .31),
		"victory": chime([50, 57, 62, 66, 69, 74, 81, 86], .124, .28, .46),
		"weapon_switch": weapon_switch(rng),
		"reload_ready": _finish(_place(.47 * _latch(rng, 1.16), .92 * _latch(rng, .85), .042), .66),
	}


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


def switch_sounds():
	"""Mechanical and energy cues for the incoming weapon. Independent seeds preserve other assets."""
	for i, wid in enumerate(("pierce_pistol", "flamethrower", "shotgun", "assault_rifle",
							 "sniper", "machine_gun", "taser", "emp_launcher", "grenade_launcher")):
		rng = np.random.default_rng(7800 + i)
		t = _time(.53)
		x = .045 * _band(rng, t, 190, 1200) * np.exp(-((t - .107) / .073) ** 2)
		# Timings, mass and material differ for every action.
		def lock(at, pitch, gain, body=0):
			nonlocal x
			x = _place(x, gain * _latch(rng, pitch), at)
			if body:
				s = _time(.135)
				x = _place(x, gain * .82 * _sweep(s, body * 1.6, body, .012) * np.exp(-s * 26), at)

		def friction(at, length, low, high, level):
			nonlocal x
			s = _time(length)
			x = _place(x, level * _band(rng, s, low, high) * np.sin(np.pi * s / length) ** 1.4, at)

		if wid == "pierce_pistol":
			lock(.031, 1.62, .34)
			friction(.055, .065, 2300, 7700, .066)
			lock(.125, 1.35, .65)
			x = x[:int(.245 * SR)]
		elif wid == "flamethrower":
			lock(.02, .64, .48, 113)
			friction(.043, .21, 2100, 7000, .068)
			lock(.157, 1.74, .35)
			s = _time(.42)
			fire = .36 * _band(rng, s, 60, 510) + .07 * _band(rng, s, 800, 3200)
			fire += .48 * _sweep(s, 173, 54, .04) * np.exp(-s * 22)
			x = _place(x, fire * (1 - np.exp(-s * 175)) * np.exp(-s * 8), .173)
		elif wid == "shotgun":
			lock(.034, .69, .63, 104)
			friction(.037, .153, 250, 2300, .135)
			lock(.183, .83, .50)
			friction(.201, .112, 390, 2800, .15)
			lock(.304, .58, .93, 79)
		elif wid == "assault_rifle":
			lock(.04, .97, .57, 168)
			lock(.092, 1.21, .29)
			friction(.137, .078, 840, 5130, .1)
			lock(.212, 1.07, .75, 146)
		elif wid == "sniper":
			lock(.019, .9, .47)
			friction(.058, .2, 490, 4300, .078)
			lock(.249, 1.28, .39)
			lock(.333, .72, .68, 118)
			lock(.373, 1.31, .24)
		elif wid == "machine_gun":
			for j in range(6):
				lock(.018 + j * .048, .8 + j * .075, .29 + .035 * j)
			friction(.08, .241, 110, 1350, .12)
			lock(.347, .54, .83, 66)
		elif wid == "taser":
			lock(.013, 1.28, .4)
			x += (.16 * _sweep(t, 240, 1490, .23) + .08 * _sweep(t, 290, 1524, .205)) * np.exp(-((t-.22)/.125)**2)
			lock(.352, 1.67, .4)
		elif wid == "emp_launcher":
			lock(.021, .78, .47, 95)
			x += .34 * _sweep(t, 48, 178, .125) * np.sin(2 * np.pi * 13 * t)**2 * np.exp(-t*4)
			for at in (.111, .215, .26, .281, .305):
				friction(at, .016, 1300, 8500, .145)
			lock(.322, .68, .49, 87)
		else:
			lock(.018, .74, .46)
			for j in range(4):
				lock(.082 + j * .046, 1.33 - .11 * j, .28)
			friction(.109, .177, 130, 990, .12)
			lock(.314, .68, .85, 129)
			lock(.352, .92, .36, 94)
		yield wid, _finish(x, .78, .16)


def write_switch_sounds():
	for wid, sound in switch_sounds():
		write_wav(ROOT / ("switch_" + wid + ".wav"), sound)


def main() -> None:
	write_switch_sounds()
	np.random.seed(7)
	for style in ("pistol", "shotgun", "rifle", "heavy", "energy", "flame"):
		write_wav(ROOT / ("reload_" + style + ".wav"), mechanical_reload(style))
	write_wav(ROOT / "reload.wav", mechanical_reload("rifle"))
	for key, sound in reward_sounds().items():
		write_wav(ROOT / (key + ".wav"), sound)
	write_wav(ROOT / "gunshot.wav", gun_report(.25, 150, 4500, 101, .32))
	write_wav(ROOT / "shot_pistol.wav", shot_pistol())
	write_wav(ROOT / "shot_shotgun.wav", shot_shotgun())
	write_wav(ROOT / "shot_assault.wav", gun_report(.155, 127, 5200, 103, .23))
	write_wav(ROOT / "shot_sniper.wav", shot_sniper())
	write_wav(ROOT / "shot_mg.wav", gun_report(.132, 100, 3600, 105, .19))
	write_wav(ROOT / "shot_flame.wav", shot_flame())
	write_wav(ROOT / "shot_taser.wav", shot_laser_bazooka())
	write_wav(ROOT / "charge_laser.wav", charge_laser_loop())
	# Grenade launcher uses the legacy shot_emp key. EMP uses emp_shot.
	write_wav(ROOT / "shot_emp.wav", shot_grenade())
	write_wav(ROOT / "emp_shot.wav", shot_emp_dull())
	write_wav(ROOT / "emp_blast.wav", emp_blast_dull())
	# Explosions
	write_wav(ROOT / "explosion.wav", explosion_boom(.96, 777))
	write_wav(ROOT / "support_bomb.wav", explosion_boom(.71, 888))
	write_wav(ROOT / "support_mine.wav", explosion_boom(.46, 999))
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
