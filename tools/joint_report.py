"""Generate the 72-order report from matched 120-second Godot trials.

python -B tools/measure_synergy.py .godot/joint_post.jsonl --growth growth joint --seconds 120 --workers 3 --seeds 1701 4591
python -B tools/joint_report.py .godot/joint_post.jsonl
"""
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
REPORT = ROOT / "site/docs/joint-report.html"
CAT = json.loads((ROOT / "data/synergies.json").read_text(encoding="utf8"))
START = '<script type="application/json" id="data">'


def build(source):
    results = {}
    for line in source.read_text(encoding="utf8").splitlines():
        row = json.loads(line)
        key = row["a"], row["b"], row["mode"], row["targets"], row["seed"]
        assert key not in results and row["seconds"] == 120 and row.get("hp_cycles", 1) == 1
        assert len(row["timeline"]) == 12
        for n, _, free, left, right, _ in row["timeline"]:
            assert n+free == left+right+(2 if row["b"] else 1)
        results[key] = row
    assert len(results) == 612
    fired = set()
    entries = []
    for key, spec in CAT["joints"].items():
        a, b = key.split(">")
        entry = dict(name=spec["name"], order=[CAT["states"][w]["name"] for w in (a,b)], runs=[])
        for targets in (1,5):
            for seed in (1701,4591):
                group = [results[x,y,mode,targets,seed] for x,y,mode in (
                    (a,"","solo"),(b,"","solo"),(a,b,"growth"),(a,b,"joint"))]
                joint = group[-1]
                fired.update(joint["joints"])
                hits = [joint["joints"].get(k,0) for k in (key, b+">"+a)]
                assert sum(hits) <= 10 and sum(hits)>0
                damage = [r["timeline"][-1][1] for r in group]
                entry["runs"].append([targets,seed,*damage,*hits])
        entries.append(entry)
    assert fired == set(CAT["joints"])
    text = REPORT.read_text(encoding="utf8")
    head, sep, tail = text.partition(START)
    assert sep and "</script>" in tail
    data = json.dumps(entries, ensure_ascii=False, separators=(",",":")).replace("<", "\\u003c")
    REPORT.write_text(head+START+data+"</script>"+tail.split("</script>",1)[1], encoding="utf8")


if __name__ == "__main__":
    build(Path(sys.argv[1]))
