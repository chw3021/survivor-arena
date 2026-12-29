"""Run isolated Godot tests locally and before exporting the Pages build."""
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
sys.stdout.reconfigure(encoding="utf-8")
subprocess.run([sys.executable, "tools/balance.py", "check"], check=True)
engine = shutil.which("godot")
if not engine:
    raise SystemExit("Godot executable not found")
for case in ("ui_themes", "first_pick_gems", "stage_layout", "map_scale", "bushes", "augment_catalog", "offer_weights", "expedition", "ascension", "release", "style", "polish", "card_input", "crowd", "synergies", "synergy_growth", "weapon_traits", "support_traits", "dps", "arsenal", "arsenal_effects",
             "arsenal_ranged", "lab_limits", "unified", "rockets", "monster_guide", "enemy_attacks"):
    home = ROOT / ".godot" / "ui-preview" / f"test-{case}"
    home.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, APPDATA=str(home), XDG_DATA_HOME=str(home))
    result = subprocess.run(
        [engine, "--headless", "--fixed-fps", "60", "--path", ".", "-s", f"res://tools/check_{case}.gd"],
        env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8", errors="replace", timeout=240,
    )
    log = result.stdout
    (ROOT / ".godot" / f"test-{case}.log").write_text(log, encoding="utf8")
    if result.returncode or "ERROR:" in log or "leaked at exit" in log:
        print(log[-5000:])
        raise SystemExit(f"{case} failed")
    print(case, "PASS", flush=True)
