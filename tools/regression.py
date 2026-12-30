"""Run isolated Godot tests locally and before exporting the Pages build."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

# Pre-elemental fixtures are kept for the old rules at a6b4c75. Their weapon,
# augment, stance and pair assertions do not describe the live combat system.
LEGACY_CASES = (
    "arsenal", "arsenal_effects", "arsenal_ranged", "lab_limits", "unified",
    "rockets", "weapon_traits", "support_traits", "synergies", "synergy_growth",
    "augment_catalog", "offer_weights",
)
CASES = (
    "elements", "elemental_progress", "elemental_ui",
    "ui_themes", "first_pick_gems", "stage_layout", "map_scale", "bushes",
    "expedition", "ascension", "release", "style", "polish", "card_input",
    "crowd", "dps", "monster_guide", "enemy_attacks",
)

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
sys.stdout.reconfigure(encoding="utf-8")
subprocess.run([sys.executable, "tools/balance.py", "check"], check=True)
engine = shutil.which("godot")
if not engine:
    raise SystemExit("Godot executable not found")
preview = ROOT / ".godot" / "ui-preview"
preview.mkdir(parents=True, exist_ok=True)
for case in CASES:
    # Each run starts with a clean save, even after a previous interrupted test.
    with tempfile.TemporaryDirectory(prefix=f"test-{case}-", dir=preview) as home:
        env = dict(os.environ, APPDATA=home, XDG_DATA_HOME=home)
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
