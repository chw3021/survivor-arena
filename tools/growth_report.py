"""Publish the equal-budget link comparison (the game never reads this snapshot).

Run from the project root after Godot import. A fresh plain run uses the
current combat formulas with XP disabled. For a historical patch comparison,
use --reuse with the original solo and plain rows and rerun growth only.
python tools/measure_synergy.py .godot/growth2.jsonl --growth growth plain --seconds 120 --workers 4
python tools/growth_report.py .godot/growth2.jsonl
"""
import argparse
import csv
import json
import math
from pathlib import Path
from statistics import mean, median

ROOT = Path(__file__).resolve().parents[1]
CAT = json.loads((ROOT / "data/synergies.json").read_text(encoding="utf8"))
SEEDS = (1701, 4591)
TARGETS = (1, 5)
PERIOD = 10
STAGES = ((2, 5), (6, 9), (10, 13), (2, 13))


def read_log(path):
    result = {}
    for row in map(json.loads, path.read_text(encoding="utf8").splitlines()):
        key = tuple(row[k] for k in ("a", "b", "mode", "targets", "seed"))
        if key in result or row["seconds"] != PERIOD*12 or len(row["timeline"]) != 12 or row.get("hp_cycles",1) != 1:
            raise ValueError(f"Invalid or duplicate test {key}")
        if row["b"] and not row["forward"]:
            raise ValueError(f"No forward synergy {key}")
        previous = [1, 0, 0, 0, 0, 0]
        for paid, step in enumerate(row["timeline"], 2):
            cost, damage, free, left, right, xp = step
            if (cost != paid or left+right+(2 if row["b"] else 1) != paid+free
                    or not math.isfinite(damage) or max(left, right) > 12 or free > paid
                    or not max(0,6*free-1) <= xp <= 77
                    or (row["mode"] != "growth" and (free or xp))
                    or any(a < b for a, b in zip(step, previous))):
                raise ValueError(f"Invalid progress {key} at card {paid}")
            previous = step
        result[key] = row
    return result


def collect(log):
    data = []
    for key, info in CAT["combos"].items():
        a, b = key.split(">")
        for n in TARGETS:
            for seed in SEEDS:
                rows = [log[w, "", "solo", n, seed] for w in (a, b)]
                rows.extend(log[a, b, m, n, seed] for m in ("plain", "growth"))
                after = rows[-1]
                history = []
                for steps in zip(*(r["timeline"] for r in rows)):
                    history.append([s[1] for s in steps] + steps[-1][2:])
                data.append([info["id"], n, seed, after["forward"], after["reverse"], history])
    return data


def dps(row, start, end):
    series = row[5]
    seconds = PERIOD*(end-start+1)
    return [(series[end-2][i] - (series[start-3][i] if start > 2 else 0))/seconds for i in range(4)]


def summary(rows):
    for n in TARGETS:
        group = [r for r in rows if r[1] == n]
        for lo, hi in STAGES:
            values = {key: [] for key in range(1, 73)}
            for row in group:
                a, b, plain, growth = dps(row, lo, hi)
                values[row[0]].append([100*(v/max(a, b)-1) for v in (plain, growth)])
            before, after = [
                {key: mean(x[i] for x in trials) for key, trials in values.items()} for i in (0, 1)
            ]
            order = sorted(after, key=after.get)
            print(n, lo, hi, "median", round(median(before.values()), 1), round(median(after.values()), 1),
                  "wins", sum(x > 0 for x in after.values()), "range",
                  [(i,round(after[i],1)) for i in order[:5]+order[-5:]])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    args = parser.parse_args()
    rows = collect(read_log(args.input))
    summary(rows)
    names = {}
    for pair, c in CAT["combos"].items():
        names[c["id"]] = [*(CAT["states"][w]["name"] for w in pair.split(">")), c["name"]]
    source = Path(__file__).with_suffix(".html").read_text(encoding="utf8")
    embedded = json.dumps(dict(names=names,rows=rows), separators=(",",":"), ensure_ascii=False)
    page = ROOT / "site/docs/synergy-growth.html"
    page.write_text(source.replace("/*RESULTS*/",embedded.replace("<", "\\u003c")),encoding="utf8")
    out = ROOT / "build"
    out.mkdir(exist_ok=True)
    (out / ".gdignore").touch()
    with (out / "synergy-growth.csv").open("w", newline="", encoding="utf-8-sig") as f:
        csv_out = csv.writer(f)
        csv_out.writerow(["번호","선행","후속","연계","표적 수","시드","일반 카드 수","선행 단독 DPS",
                          "후속 단독 DPS","성장 전 교체 DPS","성장 후 교체 DPS","누적 무료 강화",
                          "선행 젬","후속 젬","연계 경험치","120초 정방향 횟수","120초 역방향 횟수"])
        for r in rows:
            for cost, step in enumerate(r[5], 2):
                csv_out.writerow([r[0], *names[r[0]], r[1], r[2], cost,
                                  *(round(v,3) for v in dps(r,cost,cost)), *step[4:], r[3], r[4]])


if __name__ == "__main__":
    main()
