"""Compare two revisions of the 36 joint attacks with equal-time weapon rotation.

For each revision run tools/measure_synergy.py twice with --rotation equal
and --rotation equal-1s, --growth joint --seconds 60 --hp-cycles 12
--seeds 1701 4591 7639 9151 11311 15497. Pass the four JSONL files here in
before2, before1, after2, after1 order. --check-only leaves the site unchanged.
"""
import argparse
import json
import math
from pathlib import Path
from statistics import mean, median

ROOT = Path(__file__).resolve().parents[1]
TRAIN = [1701, 4591, 7639, 9151]
VALIDATION = [11311, 15497]
SECONDS = 60
FRAMES = SECONDS * 60
PERIODS = {"equal": 2, "equal-1s": 1}
SOURCE = ROOT / "site/docs/synergy-balance.json"
NOTES = [
    "두 버전 모두 무기 계열 보너스를 없애고 합동 공격을 조합별로 하나씩 통합한 상태입니다.",
    "자동화기의 출혈을 터뜨릴 때 추가로 주는 피해를 한 발의 400%에서 200%로 낮췄습니다. 실버는 140%, 골드는 200%, 프리즘은 260%입니다.",
    "일반 적을 상대로 연계에 성공하면 1점 대신 2점을 얻습니다. 엘리트 2점, 보스 3점, 반대 방향 연계 시 추가 1점은 그대로입니다.",
    "자동화기의 럭키7은 7번째 탄창의 첫 7발에만 직격 피해를 7배로 높입니다. AK 폭발과 도탄, 연계 추가 피해는 일반탄을 기준으로 계산합니다.",
    "교체 직전에 날아간 다른 무기의 탄환으로 AK 명중 횟수가 쌓이거나 샷건의 폭발이 발생하던 문제를 수정했습니다.",
    "샷건과 EMP발사기처럼 단독 사격보다 약했던 조합의 합동 공격을 강화했습니다. 주변에 다른 적이 있을 때와 없을 때의 피해 한도를 따로 조정했습니다.",
]


def joint_keys(catalog):
    """Map all 72 ordered pairs to the 36 keys recorded by JointAttack.fired."""
    weapons, combos, joints = catalog["states"], catalog["combos"], catalog["joints"]
    pairs = {f"{a}>{b}" for a in weapons for b in weapons if a != b}
    if len(weapons) != 9 or set(combos) != pairs or {v["id"] for v in combos.values()} != set(range(1, 73)):
        raise ValueError("Expected 9 weapons and 72 unique directional links")
    canonical = {}
    for key in pairs:
        a, b = key.split(">")
        reverse = f"{b}>{a}"
        canonical[key] = key if combos[key]["id"] < combos[reverse]["id"] else reverse
    if set(joints) != set(canonical.values()) or {v["pair"] for v in joints.values()} != set(range(1, 37)):
        raise ValueError("Expected 36 canonical joint attacks")
    return canonical


def timeline(row):
    """Validate cumulative Godot counters, then report per-window damage."""
    damage, free = [], []
    prev_total = prev_bonus = prev_left = prev_right = prev_xp = 0
    slots = 2 if row["b"] else 1
    for i, (cost, total, bonus, left, right, xp) in enumerate(row["timeline"], 2):
        if (not all(type(v) is int for v in (cost, bonus, left, right, xp))
                or cost != i or not prev_bonus <= bonus <= cost
                or not prev_left <= left <= 12 or not prev_right <= right <= 12
                or left + right + slots != cost + bonus
                or not prev_xp <= xp <= 77 or (bonus and xp < 6 * bonus - 1)
                or (slots == 1 and (bonus or right or xp))):
            raise ValueError(f"Invalid card budget or growth at {i} paid cards")
        if not math.isfinite(total) or total < prev_total:
            raise ValueError(f"Invalid damage at {i} paid cards")
        damage.append(round(total - prev_total, 2))
        free.append(bonus)
        prev_total, prev_bonus, prev_left, prev_right, prev_xp = total, bonus, left, right, xp
    if prev_total <= 0 or not math.isclose(prev_total / SECONDS, row["dps"], abs_tol=.006):
        raise ValueError("DPS does not match recorded damage")
    return damage, free


def check_joint(row, canonical):
    a, b = row["a"], row["b"]
    if not b:
        if row.get("joints") or row.get("joint_triggers") or row.get("joint_damage", 0) != 0:
            raise ValueError("Solo trial has joint activity")
        return 0, 0.0
    forward, reverse = f"{a}>{b}", f"{b}>{a}"
    fired, triggers = row["joints"], row["joint_triggers"]
    amount = row["joint_damage"]
    if (not isinstance(fired, dict) or not isinstance(triggers, dict)
            or set(fired) - {canonical[forward]} or set(triggers) - {forward, reverse}
            or any(type(n) is not int or n < 1 for n in [*fired.values(), *triggers.values()])):
        raise ValueError("Wrong joint attack or trigger direction")
    count = sum(fired.values())
    # Each activation requires one charge in each direction and another successful link.
    if (count > 5 or count != sum(triggers.values())
            or count + triggers.get(forward, 0) > row["forward"]
            or count + triggers.get(reverse, 0) > row["reverse"]):
        raise ValueError("Joint triggers do not match successful links")
    if (not math.isfinite(amount) or not 0 <= amount <= row["timeline"][-1][1]
            or (count == 0 and amount != 0)):
        raise ValueError("Invalid cumulative joint damage")
    return count, float(amount)


def load_runs(path, weapons, canonical, revision, rotation):
    expected = {(a, b, n, seed) for a in weapons for b in ["", *weapons] if a != b
                for n in (1, 5) for seed in TRAIN + VALIDATION}
    results = {}
    for line_no, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        try:
            row = json.loads(line)
            a, b = row["a"], row["b"]
            key = a, b, row["targets"], row["seed"]
            if (row["rotation"] != rotation or row["ruleset"] != revision or key not in expected
                    or row.get("timing") != "tick-first"
                    or key in results or row["mode"] != ("joint" if b else "solo")
                    or row["picks"] != 0 or row["seconds"] != SECONDS
                    or row["hp_cycles"] != 12 or len(row["timeline"]) != 12):
                raise ValueError(f"Unexpected or duplicate trial {key}")
            swaps = SECONDS // PERIODS[rotation] - 1 if b else 0
            forward, reverse = row["forward"], row["reverse"]
            if (row["held"] != ([FRAMES // 2, FRAMES // 2] if b else [FRAMES, 0])
                    or row["swaps"] != swaps or type(forward) is not int or type(reverse) is not int
                    or not 0 <= forward <= (swaps + 1) // 2 or not 0 <= reverse <= swaps // 2):
                raise ValueError("Invalid rotation or link counts")
            damage, free = timeline(row)
            joint, joint_damage = check_joint(row, canonical)
            results[key] = dict(a=a, b=b, n=int(row["targets"]), seed=int(row["seed"]),
                                rotation=rotation, damage=damage, free=free, held=row["held"], swaps=swaps,
                                forward=forward, reverse=reverse, joint=joint, jointDamage=joint_damage)
        except (KeyError, TypeError, ValueError, IndexError) as exc:
            raise ValueError(f"{path}:{line_no}: {exc}") from exc
    if results.keys() != expected:
        raise ValueError(f"Missing {len(expected - results.keys())} trials from {path}")
    return [results[k] for k in sorted(results)]


def load_phase(paths, catalog, canonical, revision):
    rows = []
    solos = {}
    for rotation, path in zip(PERIODS, paths):
        batch = load_runs(path, catalog["states"], canonical, revision, rotation)
        for row in batch:
            if row["b"]:
                continue
            key = row["a"], row["n"], row["seed"]
            if solos.setdefault(key, row["damage"]) != row["damage"]:
                raise ValueError(f"Solo results differ between rotations for {key} in {revision}")
        rows.extend(batch)
    return rows


def summary(data, phase, rotation, n, seeds):
    totals = {}
    for row in data[phase]:
        if row["rotation"] == rotation and row["n"] == n and row["seed"] in seeds:
            totals.setdefault((row["a"], row["b"]), []).append(sum(row["damage"]) / SECONDS)
    gain = sorted((((mean(values) + mean(totals[b, a])) / 2
                    / max(mean(totals[a, ""]), mean(totals[b, ""])) - 1) * 100, a, b)
                  for (a, b), values in totals.items() if b and a < b)
    values = [x for x, _, _ in gain]
    print(phase, rotation, n, len(seeds), "median/mean", round(median(values), 2), round(mean(values), 2),
          "wins", sum(v > 0 for v in values), "tails", sum(v < -10 for v in values),
          sum(v > 30 for v in values), "min", gain[0], "max", gain[-1])


def build(before2, before1, after2, after1, *, check_only=False):
    catalog = json.loads((ROOT / "data/synergies.json").read_text(encoding="utf-8"))
    canonical = joint_keys(catalog)
    data = dict(seconds=SECONDS, train=TRAIN, validation=VALIDATION,
                weapons={k:v["name"] for k,v in catalog["states"].items()}, notes=NOTES)
    data["before"] = load_phase((before2, before1), catalog, canonical, "unified-joint-v4")
    data["after"] = load_phase((after2, after1), catalog, canonical, "unified-joint-v6")
    for pre, post in zip(data["before"], data["after"]):
        if not pre["b"] and pre["a"] != "assault_rifle" and pre["damage"] != post["damage"]:
            raise ValueError(f"Unexpected change to solo control {pre['a']} seed {pre['seed']}")
    phases = ("before", "after")
    if not check_only:
        # One compact row per trial keeps later measurement diffs reviewable.
        encoder = json.JSONEncoder(ensure_ascii=False, allow_nan=False, separators=(",", ":"))
        out = encoder.encode({k:v for k,v in data.items() if k not in phases})[:-1]
        for phase in phases:
            out += ',\n"' + phase + '":[\n' + ',\n'.join(map(encoder.encode, data[phase])) + '\n]'
        SOURCE.write_text(out + "\n}\n", encoding="utf-8")
    for seeds in (TRAIN, VALIDATION, TRAIN + VALIDATION):
        for rotation in PERIODS:
            for n in (1, 5):
                for phase in phases:
                    summary(data, phase, rotation, n, seeds)
    print("Validated", sum(len(data[phase]) for phase in phases), "trials")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("before2", "before1", "after2", "after1"):
        parser.add_argument(name, type=Path)
    parser.add_argument("--check-only", action="store_true", help="validate and summarize without writing the site")
    args = parser.parse_args()
    build(args.before2, args.before1, args.after2, args.after1, check_only=args.check_only)
