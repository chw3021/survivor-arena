"""Rebuild the 36 short, non-musical joint combat cues with python -B tools/gen_joint_sfx.py."""
import json
from pathlib import Path
import wave

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
RATE = 22050
# Impact times (ms), texture for the transitions, reinforcement on the last hit.
PROFILES = [
    ([0, 95, 170, 225, 270, 303], "suck", "fire"),        # 불길 역류
    ([0, 186, 238], "suck", "shell"),
    ([0, 127, 254, 381], "tick", "tap"),
    ([0, 208], "suck", "crack"),
    (list(range(0, 992, 62)), "spin", "tap"),
    ([0, 174, 285], "beam", "ting"),
    ([0, 288, 555, 820], "buzz", "zap"),
    ([0, 121, 238], "air", "blast"),
    ([0, 80, 216, 248], "fire", "shell"),                 # 역화
    ([0, 194, 391], "fire", "tap"),
    ([0, 140, 290], "suck", "crack"),
    (list(range(0, 1150, 117)), "spin", "fire"),
    ([0, 68, 142, 210, 283, 347], "beam", "fire"),
    ([0, 498, 996], "fire", "zap"),
    ([0, 271, 537], "air", "blast"),
    (list(range(0, 570, 95)), "tick", "shell"),            # 포위 사격
    ([0, 66, 107, 180], "suck", "crack"),
    ([0, 41, 160, 201, 320, 361, 487, 528], "spin", "shell"),
    ([0, 119, 239, 360, 480], "tick", "beam"),
    ([0, 108, 187, 253, 296, 400], "suck", "zap"),
    ([0, 88, 200, 450, 711], "tick", "blast"),
    ([0, 55, 125, 256], "tick", "crack"),                  # 삼각 조준
    ([0, 108, 200, 309, 401, 511, 610, 706], "air", "tap"),
    ([0, 121, 235, 380, 496, 623], "beam", "tap"),
    ([0, 156, 311, 458], "buzz", "zap"),
    ([0, 159, 317, 480, 641], "air", "blast"),
    ([0, 81, 167, 255, 351, 449, 573], "spin", "crack"),   # 공성 사격
    ([0, 109, 210, 326], "suck", "beam"),
    ([0, 141, 498], "buzz", "crack"),
    ([0, 125, 275, 339], "suck", "blast"),
    (list(range(0, 705, 88)), "beam", "tap"),              # 광선 개틀링
    (list(range(0, 950, 82)), "spin", "zap"),
    ([0, 213, 417, 630], "air", "blast"),
    ([0, 151, 321, 447, 597, 746, 903, 1040], "buzz", "beam"),
    ([0, 265, 516, 752, 939], "spin", "blast"),
    ([0, 98, 173, 232, 278, 350, 474], "suck", "blast"),
]
VOICE = dict(pierce_pistol="ting", flamethrower="fire", shotgun="shell", assault_rifle="tap",
             sniper="crack", machine_gun="chug", taser="beam", emp_launcher="zap",
             grenade_launcher="blast")


def cue(index, first, second):
    times, motion, impact = PROFILES[index - 1]
    rng = np.random.default_rng(4500 + index)
    t = np.arange(round((times[-1] * .001 + .46) * RATE)) / RATE
    raw = rng.standard_normal(len(t))

    def smooth(width):
        return np.convolve(raw, np.full(width, 1 / np.sqrt(width)), "same")

    hiss, grit, rumble = raw - smooth(3) * .58, smooth(12), smooth(95)

    def sweep(fr, end, dur):
        freq = np.linspace(fr, end, len(t))
        return np.sin(np.cumsum(freq) * (2*np.pi/RATE)) * np.exp(-t / dur)

    def hit(kind):
        ring = sweep(2630, 910, .032) + .5*sweep(1340, 2200, .053)
        if kind == "ting":
            return .33 * ring + .45 * hiss*np.exp(-t/.022) + sweep(300, 60, .028)
        if kind == "shell":
            return 1.35*sweep(131, 44, .071) + (.74*grit+.54*hiss)*np.exp(-t/.074) + .19*ring
        if kind == "tap":
            return sweep(244, 55, .026) + (.73*hiss+.62*grit)*np.exp(-t/.024)
        if kind == "chug":
            return sweep(166, 58, .05) + (.21*ring+.62*grit)*np.exp(-t/.043)
        if kind == "crack":
            return (1.33*raw+.72*grit)*np.exp(-t/.024) + .56*rumble*np.exp(-t/.114) + sweep(197, 31, .053)
        if kind == "fire":
            return (.54*rumble+.4*grit+.26*raw)*np.exp(-t/.123)
        if kind == "beam":
            return .7*sweep(1770, -11018, .066) + .44*sweep(916, -3822, .082)
        if kind == "zap":
            return ((.55*raw+.56*grit)*(np.sin(653*t)>0)+.38*np.sign(sweep(210, -2104, .09)))*np.exp(-t/.079)
        if kind == "blast":
            return (rumble*.85+grit*.57)*np.exp(-t/.115) + 1.4*sweep(83, 18, .11)+.6*hiss*np.exp(-t/.037)
        raise ValueError(kind)

    progress = np.clip(t / (times[-1] * .001), 0, 1)
    bed = {
        "suck": (.44 * grit + .24 * hiss) * progress**2,
        "air": (.21*rumble+.16*hiss),
        "fire": .22*grit+.21*rumble+.16*raw,
        "tick": .11 * np.sign(sweep(1770, 2480, .09))*(np.sin(110*t)>.55),
        "buzz": (.22*grit+.13*raw+.11*np.sign(sweep(105, 330, .1)))*(np.sin(340*t)>-.34),
        "spin": (.32*grit+.36*rumble)*(.57+.43*np.cos(37*t-4*t*t)),
        "beam": .21*sweep(675, 173, .7)+.12*sweep(1280, 41, .5),
    }[motion]
    signal = bed * (np.sin(np.pi * progress)**.5)
    for i, ms in enumerate(times):
        start = round(RATE*ms/1000)
        gain = .85 if i == 0 else .59
        kind = VOICE[second if i % 2 else first]
        signal[start:] += gain * hit(kind)[:len(t)-start]
        if i == 1 or i == len(times)-1:
            signal[start:] += (.28 if i == 1 else .75) * hit(impact)[:len(t)-start]
    # Soft saturation, then remove DC, fade and quantize to mono PCM.
    signal = np.tanh(signal*.91)
    signal -= signal.mean()
    signal *= np.minimum(1, t/.001) * np.clip((t[-1]-t)/.065, 0, 1)
    signal *= min(.89/abs(signal).max(), .154/np.sqrt(np.mean(signal**2)))
    return np.round(signal*32767).astype("<i2").tobytes()


if __name__ == "__main__":
    catalog = json.loads((ROOT / "data/synergies.json").read_text(encoding="utf8"))
    for key, spec in catalog["joints"].items():
        a, b = key.split(">")
        if catalog["combos"][key]["id"] > catalog["combos"][b+">"+a]["id"]:
            continue
        number = spec["pair"]
        with wave.open(str(ROOT / "assets/sfx" / f"joint_{number:02}.wav"), "wb") as dest:
            dest.setparams((1, 2, RATE, 0, "NONE", "NONE"))
            dest.writeframes(cue(number, a, b))
