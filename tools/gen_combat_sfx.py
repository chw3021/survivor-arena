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


def mortar_incoming() -> np.ndarray:
	dur = 1.05
	n = int(dur * SR)
	t = np.arange(n) / SR
	# descending whistle
	f = np.linspace(1400, 280, n)
	phase = 2 * math.pi * np.cumsum(f) / SR
	whistle = np.sin(phase) * 0.45
	whistle += np.sin(phase * 2.01) * 0.12
	whistle *= env(n, 0.05, 0.15, 0.75, 0.25)
	# air whoosh noise
	noise = np.random.randn(n)
	# band-ish by differentiating lightly
	whoosh = np.diff(noise, prepend=noise[0]) * 0.08
	whoosh *= env(n, 0.08, 0.2, 0.55, 0.3)
	# distant thump hint at end
	thump_n = int(0.12 * SR)
	thump = np.sin(2 * math.pi * 55 * np.arange(thump_n) / SR) * env(thump_n, 0.005, 0.02, 0.4, 0.08) * 0.5
	out = whistle + whoosh
	out[-thump_n:] += thump
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.92


def electric_crackle(dur: float = 0.45) -> np.ndarray:
	n = int(dur * SR)
	t = np.arange(n) / SR
	out = np.zeros(n)
	# multiple snap bursts
	for i, tm in enumerate([0.0, 0.07, 0.14, 0.22, 0.3, 0.36]):
		bn = int(0.05 * SR)
		i0 = int(tm * SR)
		if i0 + bn > n:
			break
		bt = np.arange(bn) / SR
		snap = np.random.randn(bn) * 0.7
		zap = np.sin(2 * math.pi * (2200 + i * 300) * bt) * 0.35
		burst = (snap + zap) * env(bn, 0.001, 0.008, 0.25, 0.03)
		out[i0 : i0 + bn] += burst
	# continuous buzz bed
	buzz = np.sin(2 * math.pi * 60 * t) * 0.08 + np.sin(2 * math.pi * 120 * t) * 0.05
	buzz *= env(n, 0.01, 0.05, 0.5, 0.12)
	noise = np.random.randn(n) * 0.1 * env(n, 0.01, 0.05, 0.45, 0.12)
	out += buzz + noise
	peak = np.max(np.abs(out)) + 1e-9
	return out / peak * 0.9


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
