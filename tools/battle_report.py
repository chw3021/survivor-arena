"""Build an offline Korean report from completed simulate_runs.py battles.

python tools/battle_report.py baseline tuned precise basic random
"""

import argparse
import base64
import json
from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "build/pace-review/index.html"
SNAPSHOT = ROOT / "site/balance/battles.json"
TITLES = {
    "baseline": "패치 전",
    "tuned": "패치 후",
    "precise": "패치 후 · 패턴 회피",
    "basic": "패치 후 · 대시 없이",
    "random": "패치 후 · 무작위 선택",
    "fresh": "패치 후 · 신규 계정",
}


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def groups_from_logs(names):
    groups = []
    for name in dict.fromkeys(names):
        if not name.replace("-", "").replace("_", "").isalnum():
            raise ValueError(f"잘못된 그룹 이름  {name}")
        folder = ROOT / ".godot/battles" / name
        waves = folder / "waves.json"
        costs = read_json(waves if waves.exists() else ROOT / "build/web/balance/waves.json")["costs"]
        runs = []
        for path in sorted(folder.glob("*.json")):
            if not path.stem.isdecimal():
                continue  # waves.json is a spawn forecast, not a played battle.
            run = read_json(path)
            if run["seed"] != int(path.stem) or not (
                run["won"] or not run["alive"] or run["end"] >= 770
            ):
                raise ValueError(f"완료된 전투 기록이 아님  {path}")
            if any(pick not in offer for _, _, _, offer, pick in run["choices"]):
                raise ValueError(f"카드 선택 기록 불일치  {path}")
            # Keep every chosen card. The full offers and loadout history stay in the raw logs.
            run["choices"] = [[t, lv, kind, pick] for t, lv, kind, _, pick in run["choices"]]
            # p.xp is progress within the level. Banked XP excludes fractional carry.
            xp = damage = 0
            for i, sample in enumerate(run["samples"]):
                total = sum(costs[:sample[1] - 1]) + sample[9]
                if sample[0] != 30 * (i + 1) or total < xp or sample[8] < damage:
                    raise ValueError(f"30초 전투 기록 불일치  {path}")
                run["samples"][i] = sample[:9] + [total - xp, round((sample[8] - damage) / 30, 1)]
                xp, damage = total, sample[8]
            runs.append(run)
        if not runs:
            print(f"기록이 없어 건너뜀  {name}", file=sys.stderr)
            continue
        groups.append({"id": name, "title": TITLES.get(name, name), "runs": runs})
    if not groups:
        raise ValueError("분석할 전투 기록이 없어")
    return groups


def png(path):
    if not path.is_file():
        return ""
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode()


def catalog():
    source = (ROOT / "scripts/augment_catalog.gd").read_text(encoding="utf-8")
    rows = source.split("const CHOICES := [", 1)[1].split("\n]", 1)[0]
    cards = {}
    for line in rows.splitlines():
        if line.lstrip().startswith("{"):
            row = json.loads(line.strip().rstrip(","))
            cards[row["id"]] = [row["name"], row.get("weapon", row.get("support", "")), row["tier"]]
    blessings = source.split("const BLESSINGS := {", 1)[1].split("\n}", 1)[0]
    for key, title in re.findall(r'"(\w+)":\s*\{"name":\s*"([^"]+)"', blessings):
        cards[key] = [title, "", "blessing"]
    cards["heal_pack"] = ["체력 회복", "", "heal"]

    weapons = {row["id"]: row["name"] for row in read_json(ROOT / "data/weapons.json")}
    icons = {}
    built = ROOT / "build/web/balance/weapons.json"
    if built.is_file():
        for row in read_json(built)["weapons"]:
            weapons[row["id"]] = row["name"]
            icons[row["id"]] = png(ROOT / "assets/icons" / row["icon"])
    # The pre-class archive still includes the retired standalone machine gun.
    weapons.setdefault("machine_gun", "기관총")
    icons.setdefault("machine_gun", png(ROOT / "assets/icons/held/machine_gun.png"))
    weapons.setdefault("synergy", "직업 시너지")
    return {"cards": cards, "weapons": weapons, "icons": icons}


def render(groups):
    payload = json.dumps(dict(groups=groups, **catalog()), ensure_ascii=False,
                         separators=(",", ":"), allow_nan=False).replace("<", r"\u003c")
    template = SNAPSHOT.with_name("battles.html.in").read_text(encoding="utf-8")
    return template.replace("__DAWN__", png(ROOT / "assets/dawn.png")).replace("__DATA__", payload)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("groups", nargs="+")
    parser.add_argument("--compare", action="store_true", help="Compare two matching sweeps before/after")
    parser.add_argument("--snapshot", action="store_true",
                        help="Update the checked-in copy for the balance page")
    args = parser.parse_args()
    try:
        groups = groups_from_logs(args.groups)
        if args.compare:
            if len(groups) != 2:
                parser.error("패치 전과 후의 두 전투 폴더가 필요해")
            def lineup(group):
                return [(r["seed"], r["weapon"], r["strategy"], r["style"], r["fresh"])
                        for r in group["runs"]]
            if lineup(groups[0]) != lineup(groups[1]):
                parser.error("두 그룹의 시드, 시작 무기, 조작 방식 또는 선택 기준이 달라")
            for group, key in zip(groups, ("baseline", "tuned")):
                group.update(id=key, title=TITLES[key])
        page = render(groups)
        # Keep the offline report self-contained without the Pages navigation.
        theme = (ROOT / "site/guide.css").read_text(encoding="utf-8")
        page = page.replace("<style>", "<style>" + theme, 1)
    except (ValueError, OSError, KeyError) as error:
        parser.error(str(error))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    (OUTPUT.parent / ".gdignore").touch()
    OUTPUT.write_text(page, encoding="utf-8")
    if args.snapshot:
        if len(groups) != len(args.groups):
            parser.error("모든 전투가 완료된 후에만 배포용 데이터를 만들 수 있어")
        for name, group in zip(args.groups, groups):
            folder = ROOT / ".godot/battles" / name
            manifest = folder / "seeds.txt"
            planned = set(manifest.read_text().split()) if manifest.exists() else {p.stem for p in folder.glob("*.log")}
            if {str(r["seed"]) for r in group["runs"]} != planned:
                parser.error(f"{name} 그룹의 실행이 끝나지 않았어")
        # One trial per line so a new measurement can be reviewed independently.
        encoder = json.JSONEncoder(ensure_ascii=False, separators=(",", ":"), allow_nan=False)
        lines = []
        for group in groups:
            records = ",\n".join(encoder.encode(run) for run in group["runs"])
            header = encoder.encode({"id": group["id"], "title": group["title"]})
            lines.append(header[:-1] + ',"runs":[\n' + records + '\n]}')
        SNAPSHOT.write_text("[\n" + ",\n".join(lines) + "\n]\n", encoding="utf-8")
    print(OUTPUT, sum(len(group["runs"]) for group in groups), "판")


if __name__ == "__main__":
    main()
