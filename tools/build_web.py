"""Build the same versioned web site locally and on GitHub Pages."""
from html import escape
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


def publish_synergies(docs, lab):
    weapons = lab["weapons"]
    items = []
    for first, next_id, label, condition in lab["pairs"]:
        steps = []
        for wid in (first, next_id):
            steps.append(f'<a href="./arsenal.html#{escape(wid)}"><img alt="" src="icons/elemental/{escape(wid)}.png">{escape(weapons[wid]["name"])}</a>')
        items.append(f'<article data-first="{first}" data-next="{next_id}"><h2>{escape(label)}</h2>'
                     f'<div class="steps">{steps[0]}<span>→</span>{steps[1]}</div><p>{escape(condition)}</p></article>')
    path = docs / "synergies.html"
    page = path.read_text(encoding="utf-8").replace("<!--pairs-->", "".join(items))
    path.write_text(embed_lab(page, {"weapons": weapons, "pairs": lab["pairs"]}), encoding="utf-8")


def publish_balance(out, build):
    target = out / "balance"
    target.mkdir(exist_ok=True)
    for file in (SITE / "balance").iterdir():
        if file.suffix in (".html", ".css", ".js", ".mjs"):
            source = file.read_text(encoding="utf-8")
            (target / file.name).write_text(source.replace("__BUILD__", build), encoding="utf-8")
    for name in ("weapons", "waves"):
        shutil.copy2(SITE / "balance" / f"archive-{name}.json", target / f"{name}.json")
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
        weapons.append(dict(id=wid, name=weapon["name"], kind="weapon", icon=f"icons/elemental/{wid}.png",
                            bands=bands, innate=weapon["innate"], element=weapon["element"], reaction=weapon["reaction"]))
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
    publish_synergies(docs, lab)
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
    pace = lab["pace"]
    (docs / "pace.json").write_text(json.dumps(pace), encoding="utf-8")
    (docs / "meta-progress-data.json").write_text(
        json.dumps(progress_data(lab), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    tree = docs / "meta-progress-flow.html"
    tree.write_text(tree.read_text(encoding="utf-8").replace("__BUILD__", build), encoding="utf-8")
    icons = ASSETS / "icons"
    for name in ("held", "augments", "elemental"):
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
    # Let Godot name the engine, resource pack, worklets and splash consistently.
    subprocess.run([engine, "--headless", "--path", ".", "--export-release", "Web",
                    str(OUT / f"index-{build}.html")], cwd=ROOT, check=True)
    assemble(OUT, build)
    print(f"Built {build} in {OUT}")


if __name__ == "__main__":
    main()
