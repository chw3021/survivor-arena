"""Run full 60 Hz Godot battles with actual card offers. No account data used.

python tools/simulate_runs.py baseline --jobs 4 --count 18
python tools/simulate_runs.py basic --jobs 4 --count 9 --style basic
python tools/simulate_runs.py random --jobs 4 --style random
python tools/simulate_runs.py sweep --sweep --style precise --jobs 6
The preferred weapon is only taken if offered. Every pick and the alternatives
are saved in the JSON logs, along with thirty-second snapshots.
"""
import argparse
import concurrent.futures
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
# Opening hands sampled from ordinary runs, with one preference per weapon per set.
CASES = [
    (1701, "taser", "mixed"), (1702, "flamethrower", "area"),
    (1703, "pierce_pistol", "trigger"), (1705, "sniper", "area"),
    (1706, "emp_launcher", "focus"), (1708, "assault_rifle", "trigger"),
    (1709, "shotgun", "mixed"), (1713, "machine_gun", "focus"),
    (1717, "grenade_launcher", "mixed"),
    (1712, "taser", "area"), (1704, "flamethrower", "focus"),
    (1714, "pierce_pistol", "mixed"), (1718, "sniper", "mixed"),
    (1719, "emp_launcher", "area"), (1724, "assault_rifle", "focus"),
    (1726, "shotgun", "trigger"), (1728, "machine_gun", "trigger"),
    (1727, "grenade_launcher", "focus"),
]


# Six more complete sets. Match the actual opening hands, then rotate priorities.
SWEEP_SEEDS = [
    (2509,2505,2511,2504,2506,2502,2510,2514,2501),
    (2518,2522,2517,2520,2508,2503,2512,2516,2507),
    (2529,2533,2528,2523,2513,2524,2540,2521,2515),
    (2530,2537,2546,2527,2519,2525,2543,2535,2542),
    (2536,2538,2554,2534,2531,2526,2547,2552,2550),
    (2544,2539,2555,2545,2541,2532,2548,2557,2556),
]
MAINS = ("pierce_pistol", "flamethrower", "shotgun", "assault_rifle", "sniper",
         "machine_gun", "taser", "emp_launcher", "grenade_launcher")
PRIORITIES = ("area", "focus", "mixed", "trigger")
SWEEP = [(seed, MAINS[j], PRIORITIES[(i + j) % len(PRIORITIES)])
         for i, row in enumerate(SWEEP_SEEDS) for j, seed in enumerate(row)]


def simulate(case, args, out):
    seed, weapon, strategy = case
    engine = shutil.which("godot")
    home = ROOT / ".godot/ui-preview"
    home.mkdir(exist_ok=True, parents=True)
    name = out / str(seed)
    with tempfile.TemporaryDirectory(dir=home, prefix="draft-") as tmp:
        cmd = [engine, "--headless", "--fixed-fps", "60", "--path", ".", "-s",
               "res://tools/simulate_run.gd", "--", str(seed), weapon, strategy,
               args.style, "fresh" if args.fresh else "all"]
        with name.with_suffix(".log").open("wb") as log:
            run = subprocess.run(cmd, cwd=ROOT, timeout=900, stdout=log, stderr=subprocess.STDOUT,
                                 env=dict(os.environ, APPDATA=tmp, XDG_DATA_HOME=tmp, HOME=tmp))
    log = name.with_suffix(".log").read_text(encoding="utf8", errors="replace")
    if run.returncode or "ERROR:" in log or "RESULT " not in log:
        raise RuntimeError(f"Battle {seed} failed. Check {name}.log\n{log[:900]}")
    r = json.loads(log.split("RESULT ")[-1].splitlines()[0])
    assert all(pick in offered for _, _, _, offered, pick in r["choices"])
    assert r["won"] or not r["alive"] or r["end"] >= 770
    name.with_suffix(".json").write_text(json.dumps(r, ensure_ascii=False), encoding="utf8")
    result = "clear" if r["won"] else "timeout" if r["alive"] else "death"
    print(f'{seed} {r["weapon"]} {strategy} {result} {r["end"]} {r["level"]} {r["kills"]} {len(r["bosses"])}', flush=True)
    return r


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("name")
    parser.add_argument("--jobs", type=int, default=3)
    parser.add_argument("--count", type=int)
    parser.add_argument("--sweep", action="store_true", help="Use all 72 cases, eight per main weapon")
    parser.add_argument("--start", type=int, default=0)
    parser.add_argument("--seed-offset", type=int, default=0,
                        help="Try unseen opening hands, retaining the same weapon preferences")
    parser.add_argument("--style", choices=["careful", "basic", "random", "precise"], default="careful",
                        help="basic skips dash, precise reacts to boss warnings, random skips rerolls and "
                             "picks uniformly after the first card")
    parser.add_argument("--fresh", action="store_true")
    args = parser.parse_args()
    if not shutil.which("godot"):
        parser.error("Godot not found on PATH")
    if not args.name.replace("-", "").replace("_", "").isalnum():
        parser.error("Use a simple output folder name")
    if args.jobs < 1 or args.start < 0 or (args.count is not None and args.count < 1):
        parser.error("Invalid jobs, start or count")
    pool_cases = CASES + SWEEP if args.sweep else CASES
    cases = [(seed + args.seed_offset, weapon, strategy)
             for seed, weapon, strategy in pool_cases[args.start:args.start + (args.count or len(pool_cases))]]
    if not cases:
        parser.error("No matching trials")
    out = ROOT / ".godot/battles" / args.name
    out.mkdir(exist_ok=False, parents=True)
    shutil.copy2(ROOT / "scripts/battle_pace.gd", out)
    (out / "seeds.txt").write_text("\n".join(str(case[0]) for case in cases), encoding="utf8")
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
        runs = list(pool.map(lambda case: simulate(case, args, out), cases))
    print("CLEARED", sum(r["won"] for r in runs), "/", len(runs))


if __name__ == "__main__":
    main()
