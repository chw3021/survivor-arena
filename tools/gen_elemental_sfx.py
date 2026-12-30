"""Rebuild elemental combat cues with python -B tools/gen_elemental_sfx.py."""
import numpy as np

from gen_combat_sfx import ROOT, SR, _band, _finish, _latch, _place, _sweep, _time, write_wav


def spray(x, rng, count, span, gain, glass=False):
    """Short, irregular ice chips or embers. Keep each cluster deterministic."""
    t = _time(.068)
    for at in rng.uniform(0, span, count):
        grain = _band(rng, t, 1320, 7200) * np.exp(-t * rng.uniform(320, 800))
        if glass:
            hz = rng.uniform(1700, 4900)
            grain += .32 * _sweep(t, hz, hz * .985, .014) * np.exp(-t * 67)
        x = _place(x, grain * gain * rng.uniform(.4, 1.), at)
    return x


def pistol():
    rng = np.random.default_rng(7120)
    t = _time(.19)
    # Dry cap, pressure front, then slide and the downrange snap.
    x = .94 * _band(rng, t, 1650, 6680) * np.exp(-t * 216)
    x += .78 * _band(rng, t, 225, 1860) * np.exp(-t * 54)
    x += 1.1 * _sweep(t, 536, 122, .005) * np.exp(-t * 43)
    x += .27 * _band(rng, t, 80, 420) * np.exp(-t * 22)
    x = _place(x, .38 * _latch(rng, 1.53), .043)
    x = _place(x, .22 * _latch(rng, 1.07), .069)
    return _finish(x, .74, .28)


def hammer():
    rng = np.random.default_rng(1635)
    t = _time(.34)
    x = _band(rng, t, 130, 2340) * np.exp(-t * 36)
    x += 1.22 * _sweep(t, 183, 55, .015) * np.exp(-t * 15)
    for hz, level in [(327, .56), (771, .4), (1593, .29), (3432, .19)]:
        x += level * np.sin(np.pi * 2 * hz * t) * np.exp(-t * (11 + hz / 215))
    swing = _band(rng, t, 120, 760) * np.exp(-((t - .038) / .024) ** 2)
    x = _place(.37 * swing, x, .057)
    return _finish(_place(x, .32 * _latch(rng, .72), .14), .79, .34)


def harpoon():
    rng = np.random.default_rng(4692)
    t = _time(.34)
    x = _band(rng, t, 120, 850) * np.exp(-t * 48)
    x += .59 * _sweep(t, 1470, 368, .046) * np.exp(-t * 13)
    x += .17 * _band(rng, t, 1670, 6320) * np.exp(-t * 9)
    # Ratchet teeth skip past the spool, then the taut cable rings.
    for i, at in enumerate([0., .014, .03, .049, .072, .101, .139]):
        x = _place(x, (.55 - .05 * i) * _latch(rng, 1.61 - i * .11), at)
    ring = _sweep(t, 612, 1168, .011) + .53 * _sweep(t, 978, 1787, .011)
    return _finish(_place(x, .17 * ring * np.exp(-t * 26), .154), .75)


def frost():
    rng = np.random.default_rng(2201)
    t = _time(.207)
    jet = .29 * _band(rng, t, 840, 4750) + .14 * _band(rng, t, 200, 1120)
    jet *= (1 - np.exp(-t * 126)) * np.exp(-t * 5)
    jet *= np.clip((t[-1] - t) / .061, 0, 1)
    return _finish(spray(jet, rng, 16, .136, .31, True), .47)


def laser():
    rng = np.random.default_rng(8670)
    t = _time(.18)
    # Rounded pulse, without a hard end if firing stops between ticks.
    phase = 2 * np.pi * (316 * t + 4.5 * (1 - np.exp(-t * 94)))
    x = .48 * np.sin(phase + .53 * np.sin(phase * 2.01))
    x += .18 * np.sin(phase * 2.99) + .053 * _band(rng, t, 520, 2670)
    x *= (.88 + .12 * np.cos(2 * np.pi * 43 * t)) * (1 - np.exp(-t * 270))
    return _finish(x * np.clip((t[-1] - t) / .125, 0, 1), .37)


def crossbow():
    rng = np.random.default_rng(6152)
    t = _time(.231)
    x = .63 * _band(rng, t, 550, 7490) * np.exp(-t * 145)
    for i, level in enumerate([.43, .39, .15, .083, .09], 1):
        # Flexing limbs and the decaying harmonics of a released string.
        x += level * _sweep(t, 252 * i, 163 * i, .023) * np.exp(-t * (17 + i * 4))
    x += .18 * _band(rng, t, 1800, 4900) * np.exp(-((t - .051) / .025) ** 2)
    return _finish(_place(x, .27 * _latch(rng, 1.23), .018), .68, .13)


def disc():
    rng = np.random.default_rng(9012)
    t = _time(.407)
    spin = np.sin(2 * np.pi * (9 * t - 3.7 * t**2)) ** 4
    x = .42 * _band(rng, t, 107, 590) + .11 * _band(rng, t, 1620, 4800)
    x += .23 * _sweep(t, 1143, 363, .116)
    x *= (.21 + spin) * np.exp(-t * 5)
    return _finish(spray(x, rng, 21, .254, .135), .7)


def bomb():
    rng = np.random.default_rng(7414)
    t = _time(.31)
    x = .33 * _band(rng, t, 65, 720) * np.exp(-t * 22)
    x += .82 * _sweep(t, 246, 81, .025) * np.exp(-t * 20)
    x += .23 * _sweep(t, 498, 159, .025) * np.exp(-t * 23)
    x = _place(x, .46 * _latch(rng, .74), .006)
    return _finish(_place(x, .28 * _latch(rng, .69), .121), .72, .16)


def prism():
    rng = np.random.default_rng(1068)
    t = _time(.255)
    x = .31 * _band(rng, t, 830, 4360) * np.exp(-t * 86)
    for target in [1013, 1456, 2378]:
        x += .2 * _sweep(t, 1417, target, .039) * np.exp(-t * 17)
    return _finish(spray(x, rng, 10, .141, .15, True), .56)


def ignite():
    rng = np.random.default_rng(7864)
    t = _time(.368)
    x = .41 * _band(rng, t, 67, 418) + .11 * _band(rng, t, 610, 3800)
    x *= (1 - np.exp(-t * 70)) * np.exp(-t * 9)
    return _finish(spray(x, rng, 31, .273, .23), .67)


def shatter():
    rng = np.random.default_rng(6725)
    t = _time(.321)
    x = .82 * _band(rng, t, 192, 2530) * np.exp(-t * 42)
    x += .54 * _band(rng, t, 2100, 7000) * np.exp(-t * 58)
    return _finish(spray(x, rng, 42, .216, .44, True), .72)


def shock():
    rng = np.random.default_rng(6542)
    t = _time(.231)
    x = .65 * _band(rng, t, 565, 6130) + .58 * np.tanh(3 * _sweep(t, 228, 85, .079))
    x *= np.clip(4 * _band(rng, t, 72, 153), 0, 1) * np.exp(-t * 13)
    return _finish(x, .56)


def blast():
    rng = np.random.default_rng(1378)
    t = _time(.53)
    x = 1.47 * _sweep(t, 177, 42, .019) * np.exp(-t * 12)
    x += .96 * _band(rng, t, 45, 305) * np.exp(-t * 7)
    x += .83 * _band(rng, t, 355, 2440) * np.exp(-t * 23)
    return _finish(spray(x, rng, 42, .334, .24), .78, .34)


CUES = (pistol, hammer, harpoon, frost, laser, crossbow, disc, bomb,
        prism, ignite, shatter, shock, blast)


def main():
    for cue in CUES:
        x = cue()
        rms = np.sqrt(np.mean(x**2))
        x *= min(1., .135 / rms)
        if (not np.isfinite(x).all() or not .05 < rms or np.max(abs(x)) > .8
                or abs(x[0]) + abs(x[-1]) > 1e-6 or len(x) > .7 * SR):
            raise ValueError(f"Invalid audio for {cue.__name__}")
        write_wav(ROOT / f"element_{cue.__name__}.wav", x)


if __name__ == "__main__":
    main()
