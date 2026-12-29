"""Build the same versioned web site locally and on GitHub Pages."""
from html import escape
from itertools import combinations
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import time

import battle_report
import guide

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "site"
ASSETS = ROOT / "assets"
OUT = ROOT / "build" / "web"


def measure_balance(engine):
    home = ROOT / ".godot" / "ui-preview" / "balance-waves"
    home.mkdir(exist_ok=True, parents=True)
    output = ROOT / ".godot" / "balance-waves.json"
    output.unlink(missing_ok=True)
    run = subprocess.run(
        [engine, "--headless", "--fixed-fps", "60", "--quit-after", "120", "--path", ".", "-s",
         "res://tools/balance_waves.gd"], cwd=ROOT, timeout=240,
        env=dict(os.environ, APPDATA=str(home), XDG_DATA_HOME=str(home)),
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8", errors="replace",
    )
    if run.returncode or "ERROR:" in run.stdout or not output.is_file():
        raise RuntimeError("Wave analysis failed\n" + run.stdout[-3000:])
    subprocess.run([sys.executable, "tools/measure_balance.py"], cwd=ROOT, check=True)


def export_lab_guide():
    home = ROOT / ".godot" / "ui-preview" / "lab-guide"
    home.mkdir(exist_ok=True, parents=True)
    target = home / "lab-data.json"
    target.unlink(missing_ok=True)
    run = subprocess.run(
        [shutil.which("godot") or "godot", "--headless", "--fixed-fps", "60", "--path", ".",
         "--quit-after", "60", "-s", "res://tools/export_lab_guide.gd", "--", target.as_posix()],
        cwd=ROOT, timeout=120, env=dict(os.environ, APPDATA=str(home), XDG_DATA_HOME=str(home)),
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8", errors="replace",
    )
    if run.returncode or "ERROR:" in run.stdout or not target.is_file():
        raise RuntimeError("Lab guide export failed\n" + run.stdout)
    return battle_report.read_json(target)


def embed_lab(html, lab):
    marker = 'id="lab-data"></script>'
    if html.count(marker) != 1:
        raise ValueError("Expected a single lab data slot")
    payload = json.dumps(lab, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    return html.replace(marker, f'id="lab-data">{payload}</script>')


def publish_synergies(docs, lab, build):
    # Keep the matrix, effects and all 28 pairs available without JavaScript.
    catalog = battle_report.read_json(ROOT / "data/classes.json")
    by_weapon, combos = catalog["families"], catalog["combos"]
    families = list(dict.fromkeys(by_weapon.values()))
    weapons = {w["id"]: w["name"] for w in battle_report.read_json(ROOT / "data/weapons.json")
               if not w.get("starter") and not w["id"].startswith("aw_")}
    if set(lab["weapons"]) != set(weapons) or set(lab["classes"]) != set(combos):
        raise ValueError("The lab and class rosters must agree")
    if set(by_weapon) != set(weapons) or len(weapons) != 8 or len(families) != 3:
        raise ValueError("Weapon families do not match the current roster")
    index = {tuple(sorted(row["families"])): row for row in combos.values()}
    expected = {tuple(sorted((a, b))) for a in families for b in families}
    if set(index) != expected or len(combos) != 6:
        raise ValueError("Expected one class for each family combination")
    headings = "".join(f'<th scope="col" data-family="{escape(f)}">{escape(f)}</th>' for f in families)
    matrix = [f'<thead><tr><td></td>{headings}</tr></thead><tbody>']
    groups = []
    for f in families:
        cells = []
        for other in families:
            combo = index[tuple(sorted((f, other)))]
            cells.append(f'<td><a href="#{escape(combo["key"])}">{escape(combo["name"])}'
                         f'<small>{escape(combo["skill"])}</small></a></td>')
        matrix.append(f'<tr><th scope="row" data-family="{escape(f)}">{escape(f)}</th>{"".join(cells)}</tr>')
        items = "".join(f'<li><img alt="" src="icons/held/{escape(w)}.png">{escape(weapons[w])}</li>'
                        for w in by_weapon if by_weapon[w] == f)
        groups.append(f'<div><h3 data-family="{escape(f)}">{escape(f)}</h3><ul>{items}</ul></div>')
    matrix.append("</tbody>")
    options = "".join(f'<option value="{escape(w)}">{escape(weapons[w])} · {escape(by_weapon[w])}</option>'
                      for w in by_weapon)
    cards = []
    for key, c in combos.items():
        pairs = []
        for a, b in combinations(by_weapon, 2):
            if sorted((by_weapon[a], by_weapon[b])) == sorted(c["families"]):
                pairs.append(f'<li data-a="{escape(a)}" data-b="{escape(b)}">'
                             f'<a href="?v={build}&amp;rest={a}&amp;move={b}#picker">{escape(weapons[a])} + {escape(weapons[b])}</a></li>')
        if not pairs or key != c["key"]:
            raise ValueError(f"Invalid class {key}")
        grades = "".join(
            f'<div><dt>{escape(tier)}</dt><dd>{escape(effect)}</dd></div>'
            for tier, effect in zip(lab["tiers"], lab["classes"][key], strict=True))

        cards.append(
            f'<article id="{escape(key)}"><small>{escape(" × ".join(c["families"]))}</small>'
            f'<h3>{escape(c["name"])} <b>{escape(c["skill"])}</b></h3><p>{escape(c["effect"])}</p>'
            f'<dl>{grades}</dl>'
            f'<details><summary>무기 조합 {len(pairs)}종</summary><ul>{"".join(pairs)}</ul></details></article>')
    grade_options = "".join(f'<option value="{i}">{escape(tier)}</option>' for i, tier in enumerate(lab["tiers"]))
    picker = {**catalog, **{key: lab[key] for key in ("weapons", "classes", "tiers")}}
    html = embed_lab((docs / "synergies.html").read_text(encoding="utf-8"), picker)
    for marker, fragment in {"families": "".join(groups), "matrix": "".join(matrix),
                             "options": options, "grades": grade_options, "cards": "".join(cards)}.items():
        html = html.replace(f"<!--{marker}-->", fragment)
    (docs / "synergies.html").write_text(html, encoding="utf-8")



def publish_balance(out, build):
    target = out / "balance"
    target.mkdir(exist_ok=True)
    for file in (SITE / "balance").iterdir():
        if file.suffix in (".html", ".css", ".js", ".mjs"):
            source = file.read_text(encoding="utf-8")
            (target / file.name).write_text(source.replace("__BUILD__", build), encoding="utf-8")
    for name in ("weapons", "waves"):
        shutil.copy2(ROOT / ".godot" / f"balance-{name}.json", target / f"{name}.json")
    # Publish the measured sessions as a snapshot, without rerunning combat in CI.
    sessions = battle_report.read_json(battle_report.SNAPSHOT)
    (target / "battles.html").write_text(battle_report.render(sessions), encoding="utf-8")
    for tier in ("silver", "gold", "prism"):
        shutil.copy2(ASSETS / "ui" / "gems" / f"gem_{tier}.png", target)


def with_updater(html, page, build):
    script = (SITE / "update.js").read_text(encoding="utf-8")
    tag = f'<script data-page="{page}" data-build="{build}">\n{script}\n</script>'
    marker = "</body>" if page == "launch" else "</head>"
    if marker not in html:
        raise ValueError(f"Missing {marker} in {page}")
    return html.replace(marker, tag + "\n" + marker, 1)


def progress_data(lab):
    weapons = []
    for wid, weapon in lab["weapons"].items():
        cards = [lab["cards"][cid] for cid in weapon["cards"]]
        bands = {tier: [c for c in cards if c["tier"] == tier] for tier in ("silver", "gold", "prism")}
        weapons.append(dict(id=wid, name=weapon["name"], kind="weapon", icon=f"icons/held/{wid}.png",
                            bands=bands, innate=weapon["innate"], move=weapon["move"], rest=weapon["rest"]))
    return dict(weapons=weapons, supports=lab["supports"], common=lab["common"])


def publish_info(out, build):
    hub = (SITE / "index.html").read_text(encoding="utf-8")
    hub = hub.replace("./play.html", f"./play.html?v={build}")
    shutil.copy2(ASSETS / "dawn.png", out / f"dawn-{build}.png")
    hub = hub.replace("./dawn.png", f"./dawn-{build}.png")
    hub = guide.render(hub, "index.html", build)
    for name in ("NeoDunggeunmo.ttf", "NeoDunggeunmo-OFL.txt"):
        shutil.copy2(ROOT / "fonts" / name, out / name)
    (out / "index.html").write_text(with_updater(hub, "hub", build), encoding="utf-8")
    launch = (SITE / "play.html").read_text(encoding="utf-8")
    (out / "play.html").write_text(with_updater(launch, "launch", ""), encoding="utf-8")

    docs = out / "docs"
    shutil.copytree(SITE / "docs", docs, dirs_exist_ok=True)
    lab = export_lab_guide()
    arsenal = docs / "arsenal.html"
    arsenal.write_text(embed_lab(arsenal.read_text(encoding="utf-8"), lab), encoding="utf-8")
    publish_synergies(docs, lab, build)
    for basename in ("synergy-balance", "synergy-balance-archive", "arsenal-balance", "arsenal-waves"):
        report = docs / f"{basename}.html"
        results = docs / f"{basename}.json"
        payload = results.read_text(encoding="utf-8").replace("<", "\\u003c")
        html = report.read_text(encoding="utf-8")
        marker = 'id="trial-data"></script>'
        if html.count(marker) != 1:
            raise ValueError(f"Missing or ambiguous trial data slot in {basename}")
        report.write_text(html.replace(marker, f'id="trial-data">{payload}</script>'), encoding="utf-8")
        # The browser can read the embedded results offline. Avoid a second copy on Pages.
        results.unlink()
    for name in ("monster_guide.json", "enemies.json"):
        shutil.copy2(ROOT / "data" / name, docs / name)
    pace = battle_report.read_json(ROOT / ".godot/balance-waves.json")["pace"]
    (docs / "pace.json").write_text(json.dumps(pace), encoding="utf-8")
    (docs / "meta-progress-data.json").write_text(
        json.dumps(progress_data(lab), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    tree = docs / "meta-progress-flow.html"
    tree.write_text(tree.read_text(encoding="utf-8").replace("__BUILD__", build), encoding="utf-8")
    icons = ASSETS / "icons"
    for name in ("held", "augments"):
        shutil.copytree(icons / name, docs / "icons" / name, dirs_exist_ok=True)
    for file in icons.iterdir():
        if file.suffix in (".png", ".svg"):
            shutil.copy2(file, docs / "icons")
    publish_balance(out, build)
    guide.publish(out, build)


def assemble(out, build):
    base = f"index-{build}"
    game = out / (base + ".html")
    html = game.read_text(encoding="utf-8")
    for suffix in (".js", ".wasm", ".pck", ".audio.worklet.js", ".audio.position.worklet.js"):
        if not (out / (base + suffix)).is_file():
            raise FileNotFoundError(base + suffix)
    if base + ".js" not in html or base + ".pck" not in html:
        raise ValueError("Godot did not generate versioned game URLs")
    # Godot syncs its virtual filesystem to IndexedDB before invoking onExit.
    init = "const engine = new Engine(GODOT_CONFIG);"
    if html.count(init) != 1:
        raise ValueError("Godot shell changed: cannot install the save-before-update hook")
    html = html.replace(init, "GODOT_CONFIG.onExit = window.arenaOnExit;\n" + init)
    game.write_text(with_updater(html, "game", build), encoding="utf-8")

    publish_info(out, build)
    (out / "bgm").mkdir(exist_ok=True)
    for file in (ASSETS / "bgm").iterdir():
        if file.suffix in (".ogg", ".wav"):
            shutil.copy2(file, out / "bgm")

    # Publish the pointer last, after every referenced file is available.
    pointer = out / "BUILD_ID.tmp"
    pointer.write_text(f"cache-bust={build}\nexecutable={base}\n", encoding="ascii")
    pointer.replace(out / "BUILD_ID.txt")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / ".gdignore").touch()
    revision = os.environ.get("GITHUB_SHA", "")[:8]
    build = f"{time.time_ns() // 1_000_000}-{revision}{secrets.token_hex(4)}"
    engine = shutil.which("godot")
    if not engine:
        raise SystemExit("Godot not found on PATH")
    measure_balance(engine)
    # Let Godot name the engine, resource pack, worklets and splash consistently.
    subprocess.run([engine, "--headless", "--path", ".", "--export-release", "Web",
                    str(OUT / f"index-{build}.html")], cwd=ROOT, check=True)
    assemble(OUT, build)
    print(f"Built {build} in {OUT}")


if __name__ == "__main__":
    main()
