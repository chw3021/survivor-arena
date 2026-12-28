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


def measure_balance(engine):
    home = ROOT / ".godot" / "ui-preview" / "balance-waves"
    home.mkdir(exist_ok=True, parents=True)
    output = ROOT / ".godot" / "balance-waves.json"
    output.unlink(missing_ok=True)
    run = subprocess.run(
        [engine, "--headless", "--fixed-fps", "60", "--path", ".", "-s",
         "res://tools/balance_waves.gd"], cwd=ROOT, timeout=240,
        env=dict(os.environ, APPDATA=str(home), XDG_DATA_HOME=str(home)),
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8", errors="replace",
    )
    if run.returncode or "ERROR:" in run.stdout or not output.is_file():
        raise RuntimeError("Wave analysis failed\n" + run.stdout[-3000:])
    subprocess.run([sys.executable, "tools/measure_balance.py"], cwd=ROOT, check=True)


def publish_synergies(docs):
    # The web table and the game read one catalog. Keep the complete list available without JS.
    catalog = battle_report.read_json(ROOT / "data" / "synergies.json")
    states, combos = catalog["states"], catalog["combos"]
    expected = {f"{a}>{b}" for a in states for b in states if a != b}
    if len(states) != 9 or set(combos) != expected or {r["id"] for r in combos.values()} != set(range(1, 73)):
        raise ValueError("Invalid directional weapon combinations")
    joints = catalog["joints"]
    # Both directions share the joint attack of the lower-numbered entry.
    joint_keys = {}
    for key in combos:
        a, b = key.split(">")
        reverse = b + ">" + a
        joint_keys[key] = key if combos[key]["id"] < combos[reverse]["id"] else reverse
    if set(joints) != set(joint_keys.values()) or {row["pair"] for row in joints.values()} != set(range(1, 37)):
        raise ValueError("Invalid joint attacks")
    shutil.copy2(ASSETS / "vfx/joint_guide.png", docs)
    audio = docs / "sfx"
    audio.mkdir(exist_ok=True)
    for i in range(1, 37):
        shutil.copy2(ASSETS / "sfx" / f"joint_{i:02}.wav", audio)
    rows = []
    for key in combos:
        a, b = key.split(">")
        joint = joints[joint_keys[key]]
        source, target = states[a], states[b]
        row = source["link"]
        kind = escape(source["type"])
        rows.append(
            f'<tr data-a="{escape(a)}" data-b="{escape(b)}">'
            f'<th scope="row"><span>{escape(source["name"])} → {escape(target["name"])}</span></th>'
            f'<td data-type="{kind}"><b>{kind}</b><small>{escape(source["trigger"])}</small></td>'
            f'<td><b>{escape(row["name"])}</b><p>{escape(row["effect"])}</p></td>'
            f'<td><details><summary>{escape(joint["name"])}</summary><p>{escape(joint["effect"])}</p>'
            f'<small>{escape(joint["role"])} · {escape(joint["use"])}</small></details></td></tr>')
    html = (SITE / "docs" / "synergies.html").read_text(encoding="utf-8")
    embedded = json.dumps(catalog, ensure_ascii=False).replace("<", "\\u003c")
    (docs / "synergies.html").write_text(
        html.replace("<!--combos-->", "\n".join(rows)).replace('id="catalog"></script>', f'id="catalog">{embedded}</script>'),
        encoding="utf-8")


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
    publish_synergies(docs)
    for basename in ("synergy-balance", "synergy-balance-archive"):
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
    for file in (ROOT / "docs").glob("meta-progress-flow*"):
        if file.suffix in (".md", ".png"):
            shutil.copy2(file, docs)
    icons = ASSETS / "icons"
    for name in ("held", "augments"):
        shutil.copytree(icons / name, docs / "icons" / name, dirs_exist_ok=True)
    for file in icons.iterdir():
        if file.suffix in (".png", ".svg"):
            shutil.copy2(file, docs / "icons")
    publish_balance(out, build)
    guide.publish(out, build)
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
