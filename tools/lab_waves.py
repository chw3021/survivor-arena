"""Run main-game builds in independent normal-wave combat windows."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import random
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / ".godot" / "arena-waves"
DOCS = ROOT / "site" / "docs"
ENGINE = shutil.which("godot")
SECONDS = 16
WINDOWS = {"mid": (269, 4133), "late": (449, 4955)}


def read(file):
    return json.loads(file.read_text(encoding="utf8"))


def cases(validation=False):
    plans = [r for r in read(DOCS / "arsenal-balance.json")["rows"]
             if r["scenario"] == "near" and (all(r["cards"]) or not any(r["cards"]))]
    assert len(plans) == 536
    windows = WINDOWS
    if validation:
        # Each extra seed covers four different silver, gold and prism options per weapon.
        windows = {"late2": (449, 8111), "late3": (449, 14251)}
        sample = []
        for weapon in sorted({p["weapon"] for p in plans}):
            slots = [sorted({p["cards"][i] for p in plans if p["weapon"] == weapon and all(p["cards"])})
                     for i in range(3)]
            for i in range(4):
                cards = [slots[0][i], slots[1][(i+1) % 4], slots[2][(i+2) % 4]]
                sample.append(dict(weapon=weapon, cards=cards))
        plans = sample
    rows = [dict(weapon=p["weapon"], cards=p["cards"], scenario=name, seed=seed, start=start, seconds=SECONDS)
            for p in plans for name, (start, seed) in windows.items()]
    random.Random(307).shuffle(rows)
    return rows


def pairs():
    # The same recommended loadouts displayed in the game and published guide.
    from build_web import export_lab_guide
    data = export_lab_guide()
    guns = data["weapons"]
    return [dict(weapon=a, second=b, cards=guns[a]["defaults"], other=guns[b]["defaults"],
                 scenario=name, seed=seed, start=start, seconds=SECONDS)
            for name, (start, seed) in WINDOWS.items() for a in guns for b in guns if a != b]


def run(args):
    folder = OUT / (args.label + ("-" + "-".join(args.card) if args.card else ""))
    folder.mkdir(exist_ok=True, parents=True)
    started = time.monotonic()
    jobs = pairs() if args.label == "pairs" else cases(args.label.startswith("validate-"))
    keep = []
    if args.card:
        # Preserve other measurements only for changes confined to the selected cards.
        selected = {"lab:" + name for name in args.card}
        jobs = [r for r in jobs if selected.intersection(r["cards"])]
        old = read(OUT / (args.label + ".json"))
        keep = [r for r in old if selected.isdisjoint(r["cards"])]
        prior = [dict(r, result=None) for r in old if selected.intersection(r["cards"])]
        if not jobs or len(prior) != len(jobs) or any(dict(j, result=None) not in prior for j in jobs):
            raise ValueError(f"Missing or incompatible measurements for {selected}")
    workers = min(args.jobs, len(jobs))

    def worker(index):
        home = ROOT / ".godot" / "ui-preview" / f"waves-{args.label}-{index}"
        home.mkdir(exist_ok=True, parents=True)
        batch = jobs[index::workers]
        source = folder / f"{index}.json"
        source.write_text(json.dumps(batch), encoding="utf8")
        output = folder / f"{index}.jsonl"
        logfile = folder / f"{index}.log"
        command = [ENGINE, "--headless", "--fixed-fps", "10", "--path", ".", "-s",
                   "res://tools/lab_waves.gd", "--", source.as_posix(), output.as_posix()]
        with logfile.open("w", encoding="utf8") as log:
            result = subprocess.run(command, cwd=ROOT, env=dict(os.environ, APPDATA=str(home), XDG_DATA_HOME=str(home)),
                                    stdout=log, stderr=subprocess.STDOUT, timeout=7200)
        text = logfile.read_text(encoding="utf8", errors="replace")
        results = [json.loads(line) for line in output.read_text(encoding="utf8").splitlines()]
        if (result.returncode or "ERROR:" in text or f"MAIN WAVES PASS {len(batch)}" not in text
                or "leaked at exit" in text or len(batch) != len(results)):
            raise RuntimeError(f"Godot {index} failed. Check {logfile}")
        print(index, len(batch), "completed", flush=True)
        return [dict(job, result=result) for job, result in zip(batch, results)]

    with ThreadPoolExecutor(max_workers=workers) as pool:
        rows = [row for shard in pool.map(worker, range(workers)) for row in shard]
    (OUT / (args.label + ".json")).write_text(json.dumps(rows + keep, ensure_ascii=False), encoding="utf8")
    print(f"{len(rows)} cases in {time.monotonic() - started:.1f}s")


def comparisons(validation=False):
    # Preserve the published pre-tuning control. Always regenerate the main-game side.
    def key(row):
        return row["weapon"], tuple(row["cards"]), row["scenario"], row["seed"]

    prefix = "validate-" if validation else ""
    current = read(OUT / f"{prefix}main.json")
    archive = read(DOCS / "arsenal-waves.json")
    baseline = archive["validation" if validation else "rows"]
    before = {key(r): r["before"] for r in baseline}
    after = {key(r): r["result"] for r in current}
    expected = {key(r): r for r in cases(validation)}
    if (len(after) != len(current) or before.keys() != expected.keys() or after.keys() != expected.keys()
            or archive["seconds"] != SECONDS or any({**expected[key(r)], "result": r["result"]} != r for r in current)):
        raise ValueError(f"Incompatible cases in {prefix}main")
    return [dict(weapon=k[0], cards=k[1], scenario=k[2], seed=k[3], before=before[k], after=after[k])
            for k in sorted(after)]


def campaign(folder, weapons):
    if not folder.replace("-", "").replace("_", "").isalnum():
        raise ValueError("Expected a simple simulation name")
    path = ROOT / ".godot" / "battles" / folder
    results = [read(path / f"{seed}.json") for seed in (path / "seeds.txt").read_text(encoding="utf8").splitlines()]
    if sorted(r["weapon"] for r in results) != sorted(weapons):
        raise ValueError("Expected one normal run per starting weapon")
    rows = []
    for r in results:
        if (r["style"] != "precise" or r["fresh"] or r["preferred"] != r["weapon"]
                or not r["choices"] or any(pick not in offered for _, _, _, offered, pick in r["choices"])):
            raise ValueError(f"Inconsistent campaign choices for seed {r['seed']}")
        row = {k: r[k] for k in ("weapon", "second", "role", "activations", "seed", "level", "end",
                                 "kills", "won", "alive", "moveShots", "restShots", "received", "cause")}
        row["bosses"] = len(r["bosses"])
        row["picks"] = len(r["choices"])
        rows.append(row)
    return rows


def publish(runs):
    archive = read(DOCS / "arsenal-balance.json")
    catalog = (ROOT / "scripts" / "arsenal" / "catalog.gd").read_text(encoding="utf8")
    forms = [json.loads(line.strip().rstrip(",")) for line in catalog.splitlines() if line.strip().startswith('["')]
    if {"lab:" + row[0]: row[1] for row in forms} != archive["cards"]:
        raise ValueError("Weapon cards changed since the fixed target tests")
    descriptions = {"lab:" + row[0]: row[2] for row in forms}
    extra = comparisons(True)
    keep = [sum(r[label]["alive"] for r in extra) for label in ("before", "after")]
    report = dict(seconds=SECONDS, weapons=archive["weapons"], cards=archive["cards"], descriptions=descriptions,
                  scenarios={"mid": "중반", "late": "후반"}, rows=comparisons(), validation=extra)
    duos = read(OUT / "pairs.json")
    duos.sort(key=lambda r: (r["scenario"], r["weapon"], r["second"]))
    expected = sorted(pairs(), key=lambda r: (r["scenario"], r["weapon"], r["second"]))
    if [{k: v for k, v in r.items() if k != "result"} for r in duos] != expected:
        raise ValueError("Missing or outdated pair measurements")
    report["pairs"] = duos
    report["classes"] = {k: v["name"] for k, v in read(ROOT / "data/classes.json")["combos"].items()}
    report["mode"] = "main"
    report["campaign"] = campaign(runs, archive["weapons"])
    report["method"] = [
        "초기 실험은 웨이브 밸런스 조정 전의 보관 기록입니다. 본게임은 실험실 설정을 끄고 일반 전투의 무기 획득과 증강 장착을 거친 뒤 동일한 조건에서 다시 측정했습니다.",
        "일반 전투의 4분 29초와 7분 29초에 각각 빈 전장과 체력 100으로 시작합니다. 두 구간 모두 1초 뒤 특수 웨이브가 합류합니다.",
        "무기 한 자루에 실버·골드·프리즘 한 장씩 장착한 528개 조합과 무증강 8종을 구간별로 한 번씩 시험했습니다. 중반 시드는 4133, 후반 시드는 4955입니다.",
        "게임의 일반 몬스터 생성, 이동, 공격, 충돌, 드롭, 피해 처리를 초당 60회 계산했습니다. 두 기록에서 같은 구간의 출현 난수는 프레임마다 동일하게 설정합니다.",
        "봇은 1초에 6번 거리를 판단하고 공격 예고와 날아오는 탄을 피합니다. 안전하면 멈춰 조준하고, 위험할 때 이동과 대시를 사용합니다. 사망하면 그 시점까지 집계합니다.",
        "레벨은 1로 고정하고 하트 회복은 허용했습니다. 지형 장애물, 보스, 두 번째 무기와 지원 장비, 레벨업과 카드 추첨은 제외했습니다. 실제 플레이의 완주 확률과는 차이가 있습니다.",
        "처치 발동은 연소 중 처치에 따른 연쇄 연소, 주 폭발 처치에 따른 연쇄 기폭과 탄두 회수만 집계합니다. 여러 마리를 동시에 처치한 유탄·탄두 한 발은 최대 한 번입니다.",
    ]
    report["validationNote"] = (
        "후반 전투에서 무기별 4개 조합을 시드 8111과 14251로 한 번씩 더 시험했습니다. "
        f"무기당 8전, 총 64전 중 초기 실험 {keep[0]}전, 본게임 {keep[1]}전 생존했습니다. "
        "왼쪽이 초기 실험, 오른쪽이 통합된 본게임입니다. 이 표본은 전체 집계와 CSV에서 제외했습니다."
    )
    report["notes"] = [
        "권총은 쌍권총의 위력을 79%에서 84%로 높였습니다. 황금총은 이동 위력을 10% 높이고 이동 중 약점 공격 시 한 명 더 추적하며, 결투의 인장은 관통한 뒤쪽 적 때문에 연속 명중이 끊기지 않습니다.",
        "자동 샷건과 진압용 샷건은 산탄 위력을 각각 70%, 65%로 올리고 퍼짐을 줄였습니다. 이동 중 추가 퍼짐도 없앴습니다.",
        "화염방사기는 지옥의 심장과 잔불 분사기의 범위와 피해를 늘렸습니다. 잔불이 처음 닿을 때 불이 붙으며, 고열 용해는 일반 적에게 발화만으로도 약한 용해를 겁니다. 연쇄 연소로 번진 불은 둔화되지 않은 일반 적을 0.5초간 25% 느리게 합니다.",
        "유탄발사기의 이동 폭발 반경을 72px에서 66px로 줄였습니다. 중력장 유탄은 88px 안에서 최대 28px만 당기고 네이팜 유탄은 잔화 범위를 좁혔습니다.",
        "자동화기의 이동 위력을 85%에서 95%로 올렸습니다. 집중 사격으로 약점을 남길 때 둔화되지 않은 일반 적은 0.6초간 35% 느려집니다.",
        "대물 저격은 장전 시간 증가량을 15%에서 5%로 낮췄습니다.",
        "레이저 소총은 집광 렌즈의 폭과 고출력 레이저의 이동 위력을 높이고, 리피터의 이동 충전 광선 폭을 줄였습니다.",
        "바주카는 지연 구체와 이온 폭풍의 범위를 좁히고 집속 EMP의 범위를 넓혔습니다. 지연 구체의 125% 위력은 직격에만 적용합니다.",
    ]
    target = DOCS / "arsenal-waves.json"
    target.write_text(json.dumps(report, ensure_ascii=False, separators=(",", ":")).replace(
        '},{"weapon"', '},\n{"weapon"')+"\n", encoding="utf8")
    print(f"Published {len(report['rows'])} wave comparisons and {len(extra)} validation comparisons")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("label", choices=("main", "validate-main", "pairs", "report"))
    parser.add_argument("--jobs", type=int, default=8)
    parser.add_argument("--card", nargs="+", help="Re-run only builds containing one of these cards, e.g. emp_delay")
    parser.add_argument("--runs", default="unified-main", help="Normal campaign sample folder for report")
    args = parser.parse_args()
    if args.card and (not all(c.isidentifier() for c in args.card) or args.label not in ("main", "validate-main")):
        parser.error("--card requires a card identifier and a single-weapon sweep")
    if not 1 <= args.jobs <= 32:
        parser.error("Expected 1 to 32 workers")
    if args.label == "report":
        publish(args.runs)
    else:
        run(args)
