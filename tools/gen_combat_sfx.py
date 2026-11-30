# -*- coding: utf-8 -*-
"""Procedural combat SFX wavs (mechanical reload / mortar whoosh / electric crackle)."""
from __future__ import annotations

import math
import struct
import wave
from pathlib import Path

import numpy as np

ROOT = Path(r"c:\Users\chw3021\survivor-arena\assets\sfx")
SR = 44100


def write_wav(path: Path, samples: np.ndarray) -> None:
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


def click(t0: float, dur: float = 0.045, bright: float = 1.0) -> np.ndarray:
	n = int(dur * SR)
	t = np.arange(n) / SR
	noise = np.random.randn(n) * 0.55
	tone = np.sin(2 * math.pi * 1800 * t) * 0.25 + np.sin(2 * math.pi * 3200 * t) * 0.12
	body = (noise + tone) * env(n, 0.001, 0.01, 0.35, max(0.01, dur - 0.02)) * bright
	out = np.zeros(int((t0 + dur + 0.02) * SR) + 8)
	i0 = int(t0 * SR)
	out[i0 : i0 + n] += body
	return out


def mechanical_reload(style: str = "rifle") -> np.ndarray:
	rng = np.random.default_rng(abs(hash(style)) % (2**31))
	np.random.seed(abs(hash(style)) % (2**31))
	parts = []
	# magazine out / in / bolt
	times = {
		"pistol": [0.0, 0.18, 0.38],
		"shotgun": [0.0, 0.22, 0.42, 0.58],
		"rifle": [0.0, 0.16, 0.34, 0.52],
		"heavy": [0.0, 0.2, 0.4, 0.62, 0.8],
		"energy": [0.0, 0.25, 0.5],
		"flame": [0.0, 0.2, 0.45],
		"default": [0.0, 0.18, 0.4],
	}[style if style in ("pistol", "shotgun", "rifle", "heavy", "energy", "flame") else "default"]
	bright = {"pistol": 0.9, "shotgun": 1.15, "rifle": 1.0, "heavy": 1.25, "energy": 0.7, "flame": 0.85}.get(style, 1.0)
	acc = np.zeros(1)
	for i, tm in enumerate(times):
		c = click(tm, 0.05 + 0.01 * (i % 2), bright * (0.85 + 0.1 * (i % 3)))
		if len(c) > len(acc):
			acc = np.pad(acc, (0, len(c) - len(acc)))
		acc[: len(c)] += c
	# low metallic thud underlay
	n = len(acc)
	t = np.arange(n) / SR
	thud = np.sin(2 * math.pi * 90 * t) * env(n, 0.01, 0.05, 0.2, 0.35) * 0.18
	acc += thud
	# soft hiss for energy
	if style == "energy":
		hiss = rng.standard_normal(n) * env(n, 0.02, 0.1, 0.3, 0.25) * 0.12
		whine = np.sin(2 * math.pi * np.linspace(900, 1600, n) * t) * env(n, 0.02, 0.1, 0.4, 0.2) * 0.2
		acc += hiss + whine
	peak = np.max(np.abs(acc)) + 1e-9
	return acc / peak * 0.9


def _one_pole_lp(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
	"""Cheap low-pass for grit shaping (not melodic filtering)."""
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


def mortar_incoming() -> np.ndarray:
	"""Artillery inbound: dark Doppler whoosh + air rush + distant fall thud. No melodic whistle."""
	rng = np.random.default_rng(404)
	dur = 1.35
	n = int(dur * SR)
	t = np.arange(n) / SR
	# Broadband air rush with descending spectral center (Doppler fall), noise-led not sine.
	raw = rng.standard_normal(n)
	# Rising intensity into impact; slight amplitude flutter from turbulence.
	flutter = 1.0 + 0.18 * np.sin(2 * math.pi * (7.0 + 4.0 * t) * t)
	amp = env(n, 0.12, 0.35, 0.85, 0.28) * flutter
	# Layered band-limited noise: low rumble bed + mid whoosh + thin HF hiss that dies as shell falls.
	rumble = _one_pole_lp(raw, 140.0) * 1.1
	sub = _one_pole_lp(raw, 60.0) * 0.85
	whoosh = _one_pole_hp(_one_pole_lp(raw * 1.4, 1100.0), 90.0) * 0.55
	# Descending band emphasis via crossfade from brighter to darker noise (no chirp tone).
	bright = _one_pole_hp(raw, 900.0) * 0.22
	dark_w = np.linspace(0.45, 1.15, n)
	bright_w = np.linspace(0.85, 0.02, n)
	air = (rumble * dark_w + sub * dark_w + whoosh + bright * bright_w) * amp
	# Soft FM grit on filtered noise (carrier stays noise-ish, not a clean whistle).
	mod = np.cumsum(rng.standard_normal(n) * 0.004)
	grit = np.tanh(_one_pole_lp(raw, 700.0) * (1.2 + 0.8 * np.sin(2 * math.pi * 32 * t + mod))) * 0.28
	grit *= amp
	# Distant boom / ground thump near the end.
	impact_at = 0.88
	i0 = int(impact_at * SR)
	thump_n = n - i0
	tt = np.arange(thump_n) / SR
	boom = np.sin(2 * math.pi * 42.0 * tt) * np.exp(-tt * 14.0) * 1.15
	boom += np.sin(2 * math.pi * 24.0 * tt) * np.exp(-tt * 9.0) * 0.9
	boom += _one_pole_lp(rng.standard_normal(thump_n), 200.0) * np.exp(-tt * 16.0) * 0.7
	boom = np.tanh(boom * 1.8)
	# Pre-impact pressure swell (sub).
	swell = np.sin(2 * math.pi * 28.0 * t) * env(n, 0.35, 0.5, 0.25, 0.12) * 0.38
	out = air + grit + swell
	out[i0:] += boom
	# Mild clip grit, then normalize.
	out = np.tanh(out * 1.25)
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.95


def electric_crackle(dur: float = 0.45) -> np.ndarray:
	"""Harsh HV arc: irregular noise crackles, HF sizzle, bass thump. No cute sine chirps."""
	rng = np.random.default_rng(911)
	n = int(dur * SR)
	t = np.arange(n) / SR
	out = np.zeros(n)
	# Irregular arc bursts (uneven timing / length).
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
		# Broadband snap + clipped noise (arc plasma), not tonal zap.
		snap = rng.standard_normal(bn)
		snap = np.tanh(snap * (2.2 + 0.8 * rng.random()))
		# Harsh HF sizzle via differentiated / highpassed noise.
		sizzle = _one_pole_hp(snap, 2500.0) * 0.9
		# Mid crackle grit (FM-ish on noise, not a melody).
		carrier = _one_pole_lp(snap, 1800.0)
		mod_f = 90.0 + burst_i * 35.0 + rng.random() * 80.0
		grit = np.tanh(carrier * (1.5 + np.sin(2 * math.pi * mod_f * bt))) * 0.55
		# Bass thump / EMP body per burst.
		thump = np.sin(2 * math.pi * (42.0 + rng.random() * 28.0) * bt) * np.exp(-bt * 45.0) * 1.05
		thump += np.sin(2 * math.pi * (22.0 + rng.random() * 10.0) * bt) * np.exp(-bt * 30.0) * 0.55
		burst = (snap * 0.4 + sizzle * 0.5 + grit + thump) * env(bn, 0.0005, 0.004, 0.2, max(0.008, bn / SR - 0.01))
		# Soft clip for battlefield harshness.
		burst = np.tanh(burst * 2.0)
		out[i0 : i0 + bn] += burst
		t_cursor += 0.03 + rng.random() * 0.07
		burst_i += 1
	# Continuous hostile bed: 50/60Hz mains growl + hiss, no cute beep.
	mains = np.sin(2 * math.pi * 50.0 * t) * 0.22 + np.sin(2 * math.pi * 100.0 * t) * 0.1
	mains = np.tanh(mains * 3.5) * 0.28
	hiss = _one_pole_hp(rng.standard_normal(n), 2800.0) * 0.14
	bed = (mains + hiss) * env(n, 0.008, 0.04, 0.55, 0.1)
	out += bed
	# Opening EMP snap / closing residual crackle.
	open_n = min(n, int(0.05 * SR))
	ot = np.arange(open_n) / SR
	open_burst = np.tanh(rng.standard_normal(open_n) * 3.2) * env(open_n, 0.0005, 0.003, 0.15, 0.03)
	open_burst += np.sin(2 * math.pi * 38.0 * ot) * np.exp(-ot * 40.0) * 0.8
	out[:open_n] += open_burst * 1.05
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.92


def main() -> None:
	np.random.seed(7)
	write_wav(ROOT / "reload.wav", mechanical_reload("rifle"))
	write_wav(ROOT / "reload_pistol.wav", mechanical_reload("pistol"))
	write_wav(ROOT / "reload_shotgun.wav", mechanical_reload("shotgun"))
	write_wav(ROOT / "reload_rifle.wav", mechanical_reload("rifle"))
	write_wav(ROOT / "reload_heavy.wav", mechanical_reload("heavy"))
	write_wav(ROOT / "reload_energy.wav", mechanical_reload("energy"))
	write_wav(ROOT / "reload_flame.wav", mechanical_reload("flame"))
	write_wav(ROOT / "support_mortar.wav", mortar_incoming())
	write_wav(ROOT / "electric.wav", electric_crackle(0.5))
	write_wav(ROOT / "shot_emp.wav", electric_crackle(0.35))
	write_wav(ROOT / "shot_taser.wav", electric_crackle(0.28))


if __name__ == "__main__":
	main()
