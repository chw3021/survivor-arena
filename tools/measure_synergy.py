"""Matched Godot class trials. Example: python tools/measure_synergy.py .godot/classes.jsonl

Every unordered weapon pair is tested with and without the class, at the
same level, with identical weapon traits, controls, target mix and initial seed.
The boss case deliberately starts without any charge from previous encounters.
"""
import argparse
from collections import defaultdict
import concurrent.futures
import itertools
import json
import os
from pathlib import Path
import shutil
from statistics import median
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / ".godot/ui-preview"
CLASSES = json.loads((ROOT / "data/classes.json").read_text(encoding="utf8"))
FAMILIES = CLASSES["families"]
PHASES = {0: (9, 2), 4: (23, 9), 8: (42, 18)}
RULESET = "classes-v1"


def worker(jobs):
    with tempfile.TemporaryDirectory(dir=BASE, prefix="classes-") as tmp:
        batch = Path(tmp) / "jobs.json"
        out = Path(tmp) / "results.jsonl"
        batch.write_text(json.dumps(jobs), encoding="utf8")
        proc = subprocess.run([shutil.which("godot"), "--headless", "--fixed-fps", "60",
                               "--quit-after", str(60 * sum(j["seconds"] + 1 for j in jobs) + 600),
                               "--path", ".", "-s", "res://tools/measure_synergy.gd", "--", str(batch), str(out)],
                              cwd=ROOT, env=dict(os.environ, APPDATA=tmp, XDG_DATA_HOME=tmp, HOME=tmp),
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8", errors="replace", timeout=240)
        if proc.returncode or "ERROR:" in proc.stdout or not out.is_file():
            raise RuntimeError(proc.stdout[:2000] + proc.stdout[-500:])
        rows = [json.loads(line) for line in out.read_text(encoding="utf8").splitlines()]
        assert len(rows) == len(jobs)
        return rows


def trials(args):
    roles = {tuple(sorted(v["families"])): k for k, v in CLASSES["combos"].items()}
    for a, b in itertools.combinations(FAMILIES, 2):
        role = roles[tuple(sorted((FAMILIES[a], FAMILIES[b])))]
        if args.roles and role not in args.roles:
            continue
        for seed, picks, targets in itertools.product(args.seeds, args.picks, args.targets):
            level, block = PHASES[picks]
            for control in (True, False):
                yield dict(ruleset=RULESET, role=role, a=a, b=b, seed=seed, targets=targets, picks=picks,
                           level=level, block=block, control=control, seconds=args.seconds, swap=args.swap)


def summarize(rows):
    pairs = defaultdict(dict)
    for r in rows:
        key = tuple(r[k] for k in ("a", "b", "seed", "targets", "picks", "swap", "seconds"))
        assert r["control"] not in pairs[key]
        pairs[key][r["control"]] = r
    groups = defaultdict(list)
    for pair in pairs.values():
        base, real = pair[True], pair[False]
        assert base["swaps"] == real["swaps"] and base["dashes"] == real["dashes"]
        gain = (real["dps"] / base["dps"] - 1) * 100
        groups[(real["role"], real["targets"], real["level"])].append((gain, real))
    print("class targets level pairs median_gain min_gain max_gain total_procs max_stack median_uptime")
    for key, trials in sorted(groups.items()):
        gains, active = zip(*trials)
        print(*key, len(active), *(f"{f(gains):+.1f}%" for f in (median, min, max)),
              sum(r["activations"] for r in active), max(r["max_stacks"] for r in active),
              f'{median(r["uptime"] for r in active):.1%}')


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("output", type=Path)
    ap.add_argument("--seconds", type=int, default=24)
    ap.add_argument("--swap", type=int, default=4, help="Seconds per weapon, 0 disables switching")
    ap.add_argument("--workers", type=int, default=4)
    ap.add_argument("--seeds", type=int, nargs="+", default=[1701, 4591])
    ap.add_argument("--picks", type=int, choices=PHASES, nargs="+", default=list(PHASES))
    ap.add_argument("--targets", type=int, choices=(1, 8), nargs="+", default=[1, 8])
    ap.add_argument("--roles", nargs="+", choices=CLASSES["combos"])
    args = ap.parse_args()
    if not shutil.which("godot"):
        ap.error("Godot not found on PATH")
    if min(args.seconds, args.workers) < 1 or args.swap < 0:
        ap.error("Invalid seconds, workers or swap")
    BASE.mkdir(parents=True, exist_ok=True)
    jobs = list(trials(args))
    start = time.monotonic()
    print(len(jobs), "trials", flush=True)
    rows = []
    with concurrent.futures.ThreadPoolExecutor(args.workers) as pool, args.output.open("w", encoding="utf8") as stream:
        batches = [jobs[i:i+12] for i in range(0, len(jobs), 12)]
        for batch in pool.map(worker, batches):
            for row in batch:
                print(json.dumps(row), file=stream)
            rows.extend(batch)
            stream.flush()
            print(len(rows), "/", len(jobs), round(time.monotonic() - start), "s", flush=True)
    summarize(rows)


if __name__ == "__main__":
    main()
