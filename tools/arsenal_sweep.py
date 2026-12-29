"""Run deterministic lab sweeps in isolated Godot processes, one shard per worker."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / ".godot" / "sweep"
ENGINE = shutil.which("godot")
SCENARIOS = {"near": "근접 50px", "mid": "중거리 100px", "group": "밀집 4명"}


def run(args):
    folder = OUT / (args.label + ("-" + args.only if args.only else ""))
    folder.mkdir(exist_ok=True, parents=True)
    started = time.monotonic()

    def worker(index):
        home = ROOT / ".godot" / "ui-preview" / f"sweep-{args.label}-{index}"
        home.mkdir(exist_ok=True, parents=True)
        output = folder / f"{index}.jsonl"
        logfile = folder / f"{index}.log"
        command = [ENGINE, "--headless", "--fixed-fps", "10", "--path", ".", "-s",
                   "res://tools/arsenal_sweep.gd", "--", str(index), str(args.jobs),
                   str(args.seconds), str(args.seed), output.as_posix(), args.label, args.only]
        with logfile.open("w", encoding="utf8") as log:
            result = subprocess.run(command, cwd=ROOT, env=dict(os.environ, APPDATA=str(home), XDG_DATA_HOME=str(home)),
                                    stdout=log, stderr=subprocess.STDOUT, timeout=7200)
        text = logfile.read_text(encoding="utf8", errors="replace")
        if result.returncode or "ERROR:" in text or "DONE " not in text or "leaked at exit" in text:
            raise RuntimeError(f"Godot {index} failed. Check {logfile}")
        print(index, text.split("DONE ")[-1].splitlines()[0], flush=True)
        return [json.loads(line) for line in output.read_text(encoding="utf8").splitlines()]

    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        rows = [row for shard in pool.map(worker, range(args.jobs)) for row in shard]
    size = len(rows) * (1 if args.label == "pairs" else 2)
    if args.only:
        previous = json.loads((OUT / (args.label + ".json")).read_text(encoding="utf8"))
        if previous["seconds"] != args.seconds or previous["seed"] != args.seed:
            raise ValueError("Cannot merge sweeps with different settings")
        old = previous["rows"]
        def keys(batch):
            return {(r["weapon"], tuple(r["cards"]), r["scenario"]) for r in batch}
        if not rows or keys(rows) != keys(r for r in old if r["weapon"] == args.only):
            raise ValueError("Incomplete weapon sweep")
        rows.extend(r for r in old if r["weapon"] != args.only)
    package = {"seconds": args.seconds, "seed": args.seed, "rows": rows}
    (OUT / (args.label + ".json")).write_text(json.dumps(package, ensure_ascii=False), encoding="utf8")
    print(f"{size} cases in {time.monotonic() - started:.1f}s")


def publish():
    def read(label):
        raw = json.loads((OUT / f"{label}.json").read_text(encoding="utf8"))
        rows = {(r["weapon"], tuple(r["cards"]), r["scenario"]): r for r in raw.pop("rows")}
        if len(rows) != 1025 * len(SCENARIOS):
            raise ValueError(f"Incomplete sweep: {label}")
        return raw, rows

    config, before = read("before")
    after_config, after = read("after")
    if config != after_config or before.keys() != after.keys():
        raise ValueError("Duration, seed, cards or targets differ between runs")
    report = dict(config, weapons={}, cards={}, scenarios=SCENARIOS, rows=[], notes=[
        "권총은 속사 리볼버의 탄당 피해를 낮추고 쌍권총과 황금총을 강화했습니다.",
        "샷건은 근접 화력과 이동 더블배럴의 피해를 낮췄습니다. 자동 샷건과 진압용 샷건은 탄이 덜 퍼집니다.",
        "화염방사기는 슈퍼차저와 청염 분출의 피해를 낮추고 지옥의 심장과 잔불 분사기를 강화했습니다.",
        "지연 신관 유탄을 다른 유탄으로 직접 기폭하면, 새 유탄은 사라지지 않고 조준한 곳에 설치됩니다.",
        "자동화기는 기관총과 탄막 폭풍을 낮추고 MAC10의 탄당 피해를 올렸습니다.",
        "저격총은 기본 위력과 레일·유령탄의 피해 배율을 높였습니다. 스팟터 재사용은 3초로 늘리고 충격파와 대물 저격 배율은 줄였습니다. 철갑탄과 관통 궤도로 넓어진 가장자리는 55% 피해를 줍니다.",
        "레이저 소총은 이동 광선을 강화하고 리피터의 이동 충전탄과 플라즈마 폭발을 낮췄습니다. 작열 궤적이 겹쳐도 연소가 이어집니다.",
        "바주카는 집속 EMP 직격 배율과 이온 폭풍의 추가 피해를 줄였습니다.",
        "한 번의 사격으로 적 한 명에게 겹치는 열 폭발, 공명 표식 폭발, 철갑탄 파편을 각각 최대 2회로 제한했습니다.",
    ])
    for key in sorted(after):
        row = after[key]
        weapon = row["weapon"]
        report["weapons"][weapon] = row["name"]
        for card, name in zip(row["cards"], row["labels"]):
            if card:
                report["cards"][card] = name
        results = {label: [round(x / config["seconds"], 2) for x in source[key]["damage"]]
                   for label, source in (("before", before), ("after", after))}
        report["rows"].append(dict(weapon=weapon, cards=row["cards"], scenario=row["scenario"], **results))
    pairs = json.loads((OUT / "pairs.json").read_text(encoding="utf8"))
    lookup = {(row["rest"], row["move"], row["scenario"]): round(row["dps"], 2) for row in pairs.pop("rows")}
    if len(lookup) != 56 * len(SCENARIOS):
        raise ValueError("Expected 56 combinations of two weapons on each target layout")
    pairs["dps"] = {a: {b: [lookup[a, b, s] for s in SCENARIOS] for b in report["weapons"] if b != a}
                    for a in report["weapons"]}
    report["pairs"] = pairs
    target = ROOT / "site" / "docs" / "arsenal-balance.json"
    target.write_text(json.dumps(report, ensure_ascii=False, allow_nan=False, separators=(",", ":")).replace(
        '},{"weapon"', '},\n{"weapon"')+"\n", encoding="utf8")
    print(f"Published {len(report['rows'])} comparisons to {target}")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    parser = argparse.ArgumentParser()
    parser.add_argument("label", choices=("before", "after", "pairs", "report"))
    parser.add_argument("--seconds", type=int, default=15)
    parser.add_argument("--seed", type=int, default=31337)
    parser.add_argument("--jobs", type=int, default=8)
    parser.add_argument("--only", default="", help="Update one weapon in an existing solo sweep")
    args = parser.parse_args()
    if args.only and (args.label not in ("before", "after") or not args.only.isidentifier()):
        parser.error("--only requires a solo sweep and weapon identifier")
    if args.label == "report":
        publish()
    elif args.jobs < 1 or args.seconds < 1:
        parser.error("Jobs and seconds must be positive")
    else:
        run(args)
