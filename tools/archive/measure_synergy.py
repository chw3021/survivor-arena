"""Matched single-weapon, plain swap and synergy trials using real Godot shots."""
import argparse
import concurrent.futures
import itertools
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

ROOT = next(p for p in Path(__file__).resolve().parents if (p / "data/synergies.json").is_file())
BASE = ROOT / ".godot/ui-preview"
CAT = json.loads((ROOT / "data/synergies.json").read_text(encoding="utf8"))
for key, entry in CAT["combos"].items():
    entry.update(CAT["states"][key.split(">")[0]]["link"])
RULESET = "unified-joint-v7"


def read_trials(path, *, reuse=False):
    """Unversioned rows use the old shot thresholds and different effects."""
    for n, line in enumerate(path.read_text(encoding="utf8").splitlines(), 1):
        row = json.loads(line)
        if row.get("ruleset") == RULESET and row.get("timing") == "tick-first":
            yield row
        elif not reuse:
            raise ValueError(f"{path}:{n}: expected {RULESET} tick-first trials, rerun measure_synergy.py")


def worker(jobs):
    with tempfile.TemporaryDirectory(dir=BASE, prefix="links-") as tmp:
        batch = Path(tmp) / "jobs.json"
        out = Path(tmp) / "results.jsonl"
        batch.write_text(json.dumps([dict(job, ruleset=RULESET) for job in jobs]), encoding="utf8")
        proc = subprocess.run([shutil.which("godot"), "--headless", "--fixed-fps", "60",
                               "--path", ".", "-s", "res://tools/measure_synergy.gd", "--", str(batch), str(out)],
                              cwd=ROOT, env=dict(os.environ, APPDATA=tmp, XDG_DATA_HOME=tmp, HOME=tmp),
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8", errors="replace", timeout=600)
        if proc.returncode or "ERROR:" in proc.stdout or not out.is_file():
            raise RuntimeError(proc.stdout[:1600] + proc.stdout[-400:])
        rows = list(read_trials(out))
        assert len(rows) == len(jobs)
        return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("output", type=Path)
    ap.add_argument("--seconds", type=int, default=30)
    ap.add_argument("--hp-cycles", type=int, default=1, help="Health cycles per run, 12 resets health at each growth step")
    ap.add_argument("--workers", type=int, default=6)
    ap.add_argument("--batch-size", type=int, help="Trials per isolated Godot process (default 8 for growth, 32 otherwise)")
    ap.add_argument("--seeds", type=int, nargs="+", default=[1701, 4591])
    ap.add_argument("--picks", type=int, nargs="+", default=[0, 4, 8])
    ap.add_argument("--modes", nargs="+", choices=("both", "off", "forward"), default=["both", "off", "forward"])
    ap.add_argument("--priority", action="store_true", help="11 cards: bare setup and 9 upgrades on finisher vs 10 upgrades solo")
    ap.add_argument("--growth", nargs="+", choices=("growth", "plain", "joint"), help="2–13 primary cards, no free upgrades from links")
    ap.add_argument("--follow", choices=CAT["states"])
    ap.add_argument("--rotation", choices=("setup", "equal", "equal-1s"), default="setup",
                    help="setup primes hits with the first weapon, equal swaps every 2s, equal-1s every 1s")
    ap.add_argument("--reuse", type=Path, help=f"Reuse matching {RULESET} rows except --follow")
    options = ap.parse_args()
    if options.rotation != "setup" and options.growth != ["joint"]:
        ap.error("Use --growth joint for the equal-time comparison")
    BASE.mkdir(parents=True,exist_ok=True)
    jobs = []
    for seed, n in itertools.product(options.seeds, [1,5]):
        if options.growth:
            if options.seconds <= 0 or options.seconds % 12 != 0:
                ap.error("Use a positive multiple of 12 seconds for card progression")
            for wid in CAT["states"]:
                jobs.append(dict(a=wid, b="", seed=seed, targets=n, picks=0, mode="solo", seconds=options.seconds))
            for pair, mode in itertools.product(CAT["combos"],options.growth):
                a,b = pair.split(">")
                jobs.append(dict(a=a, b=b, seed=seed, targets=n, picks=0, mode=mode, seconds=options.seconds))
            continue
        if options.priority:
            for wid in CAT["states"]:
                jobs.append(dict(a=wid, b="", seed=seed, targets=n, picks=10, mode="single", seconds=options.seconds))
            for pair in CAT["combos"]:
                a,b = pair.split(">")
                jobs.append(dict(a=a, b=b, seed=seed, targets=n, picks=0, mode="priority", seconds=options.seconds))
            continue
        for level in sorted(set(options.picks + [min(12, x*2+1) for x in options.picks])):
            for wid in CAT["states"]:
                jobs.append(dict(a=wid, b="", seed=seed, targets=n, picks=level, mode="single", seconds=options.seconds))
        for level, pair, mode in itertools.product(options.picks, CAT["combos"], options.modes):
            a,b = pair.split(">")
            jobs.append(dict(a=a, b=b, seed=seed, targets=n, picks=level, mode=mode, seconds=options.seconds))
    if options.batch_size is not None and options.batch_size < 1:
        ap.error("--batch-size must be positive")
    if options.hp_cycles < 1:
        ap.error("--hp-cycles must be positive")
    for job in jobs:
        job["hp_cycles"] = options.hp_cycles
        job["rotation"] = options.rotation

    def key(row):
        return (*(row[field] for field in ("a", "b", "seed", "targets", "picks", "mode", "seconds")),
                row.get("hp_cycles", 1), row.get("rotation", "setup"))

    previous = {}
    if options.reuse:
        previous = {key(r): r for r in read_trials(options.reuse, reuse=True)
                    if "dps" in r and r["b"] != options.follow}
    reuse = [previous[key(r)] for r in jobs if key(r) in previous]
    jobs = [r for r in jobs if key(r) not in previous]
    start = time.monotonic()
    print(len(jobs), "trials",flush=True)
    with concurrent.futures.ThreadPoolExecutor(options.workers) as pool, options.output.open("w", encoding="utf8") as stream:
        for row in reuse:
            print(json.dumps(row), file=stream)
        size = options.batch_size or (8 if options.growth else 32)
        futures = [pool.submit(worker, jobs[i:i+size]) for i in range(0,len(jobs),size)]
        done = 0
        for future in concurrent.futures.as_completed(futures):
            for row in future.result():
                print(json.dumps(row), file=stream)
                done += 1
            stream.flush()
            print(done, "/", len(jobs), round(time.monotonic()-start), "s",flush=True)


if __name__ == "__main__":
    if Path(__file__).parent.name == "archive":
        raise SystemExit("Restore the archived harness in a pre-class checkout. See tools/archive/README.md")
    main()
