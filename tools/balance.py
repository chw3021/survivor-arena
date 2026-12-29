"""Check the two data tables or round-trip them through spreadsheet CSV files."""
import argparse
import csv
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
SHEET = ROOT / ".godot" / "balance"
FIELDS = {
    "weapons": ["damage", "cooldown", "range", "ammo", "reload", "speed", "pellets", "pierce", "spread"],
    "enemies": ["hp", "speed", "speed_growth", "contact"],
}


def read_data(table):
    value = json.loads((DATA / f"{table}.json").read_text(encoding="utf8"))
    if table == "enemies":
        assert set(value) == set("elite boss walker shooter kamikaze puller bruiser bomber runner".split())
        return value
    by_id = {item["id"]: item for item in value}
    assert len(by_id) == len(value) and "pistol" in by_id
    return by_id


def check(table, rows):
    for key, row in rows.items():
        for field in FIELDS[table]:
            num = row[field]
            if type(num) not in (int, float) or not math.isfinite(num) or num < 0:
                raise ValueError(f"{key}.{field} = {num!r}")
            if field in ("ammo", "pierce", "pellets") and type(num) is not int:
                raise ValueError(f"{key}.{field} must be an integer")
            if field in ("ammo", "pellets", "cooldown", "reload", "hp", "range") and num == 0:
                raise ValueError(f"{key}.{field} must be positive")
        if table == "weapons" and row["kind"] in ("projectile", "grenade", "emp_orb") and not row["speed"]:
            raise ValueError(f"{key} requires projectile speed")


def edit(table, rows, action):
    fields = FIELDS[table]
    path = SHEET / f"{table}.csv"
    if action == "export":
        SHEET.mkdir(parents=True, exist_ok=True)
        with path.open("w", encoding="utf-8-sig", newline="") as stream:
            writer = csv.writer(stream)
            writer.writerow(["id", *fields])
            for key, row in rows.items():
                writer.writerow([key, *(row[field] for field in fields)])
    if action in ("preview", "apply"):
        with path.open(encoding="utf-8-sig", newline="") as stream:
            sheet = list(csv.DictReader(stream))
        if sorted(row["id"] for row in sheet) != sorted(rows):
            raise ValueError(f"Invalid or duplicate identifiers in {path}")
        for row in sheet:
            key = row["id"]
            for field in fields:
                before = rows[key][field]
                after = type(before)(row[field])
                if before != after:
                    print(f"{key}.{field}  {before} -> {after}")
                    rows[key][field] = after
    check(table, rows)
    print(table, len(rows), "OK")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["check", "export", "preview", "apply"], default="check", nargs="?")
    action = parser.parse_args().action
    tables = {name: read_data(name) for name in FIELDS}
    for name, rows in tables.items():
        edit(name, rows, action)
    if action == "apply":
        for name, rows in tables.items():
            data = list(rows.values()) if name == "weapons" else rows
            (DATA / f"{name}.json").write_text(
                json.dumps(data, ensure_ascii=False, indent=2) + chr(10), encoding="utf8", newline=chr(10)
            )


if __name__ == "__main__":
    main()
