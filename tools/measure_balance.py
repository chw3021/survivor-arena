"""Rebuild range DPS data using the same imported Godot project as the game."""
from concurrent.futures import ThreadPoolExecutor
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SECONDS = 30
FPS = 60
SHARDS = min(4, os.cpu_count() or 1)


def measure(index):
    home = ROOT / ".godot" / "ui-preview"
    home.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=home, prefix=f"balance-{index}-") as tmp:
        result = subprocess.run(
            [shutil.which("godot") or "godot", "--headless", "--fixed-fps", str(FPS),
             "--path", ".", "-s", "res://tools/measure_balance.gd", "--",
             str(index), str(SHARDS), str(SECONDS), str(FPS)],
            cwd=ROOT, env=dict(os.environ, APPDATA=tmp, XDG_DATA_HOME=tmp, HOME=tmp),
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            encoding="utf8", errors="replace", timeout=600,
        )
        log = result.stdout
        (home / f"balance-{index}.log").write_text(log, encoding="utf8")
        files = list(Path(tmp).rglob("weapons.json"))
        if result.returncode or "ERROR:" in log or len(files) != 1:
            raise RuntimeError(f"Godot range worker {index} failed\n{log[-3000:]}")
        return json.loads(files[0].read_text(encoding="utf8"))


def main():
    with ThreadPoolExecutor(SHARDS) as pool:
        results = list(pool.map(measure, range(SHARDS)))
    ids = [row["id"] for row in results[0]]
    if len(set(ids)) != len(ids) or results[0][0]["kind"] != "starter":
        raise ValueError(f"Unexpected weapon roster {ids}")
    rows = []
    for i, job in enumerate(results[0]):
        row = results[i % SHARDS][i]
        n = 1 if row["kind"] == "starter" else 12
        if row["id"] != job["id"] or len(row["picks"]) != (0 if n == 1 else n):
            raise ValueError(f"Invalid build {row}")
        if not (ROOT / "assets" / "icons" / row["icon"]).is_file():
            raise FileNotFoundError(row["icon"])
        for mode in ("single", "multi"):
            dps = row[mode]
            values = dps if n == 1 else [row["base"][mode], *dps]
            if len(dps) != n or not all(math.isfinite(v) and v > 0 for v in values):
                raise ValueError(f"Invalid {mode} DPS {row}")
        rows.append(row)
    data = {"seconds": SECONDS, "fps": FPS, "starter": rows[0], "weapons": rows[1:]}
    path = ROOT / ".godot" / "balance-weapons.json"
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    print(f"Measured {len(rows)-1} weapons plus starter in {path}")


if __name__ == "__main__":
    main()
