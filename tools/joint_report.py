"""Generate the 72-order report from matched 120-second Godot trials.

Archived joint system only. See tools/archive/README.md before rerunning.
python -B tools/measure_synergy.py .godot/joint_post.jsonl --growth growth joint --seconds 120 --workers 3 --seeds 1701 4591
python -B tools/joint_report.py .godot/joint_post.jsonl
"""
import json
from pathlib import Path
import re
import sys

from archive.measure_synergy import CAT, ROOT, read_trials

REPORT = ROOT / "site/docs/joint-report.html"
START = '<script type="application/json" id="data">'


def build(source):
    results = {}
    for row in read_trials(source):
        key = row["a"], row["b"], row["mode"], row["targets"], row["seed"]
        assert key not in results and row["seconds"] == 120 and row.get("hp_cycles", 1) == 1
        assert len(row["timeline"]) == 12
        for n, _, free, left, right, _ in row["timeline"]:
            assert n+free == left+right+(2 if row["b"] else 1)
        results[key] = row
    assert len(results) == 612
    fired = set()
    entries = []
    for key in CAT["combos"]:
        a, b = key.split(">")
        pair = key if key in CAT["joints"] else b+">"+a
        spec = CAT["joints"][pair]
        entry = dict(name=spec["name"], order=[CAT["states"][w]["name"] for w in (a,b)], runs=[])
        for targets in (1,5):
            for seed in (1701,4591):
                group = [results[x,y,mode,targets,seed] for x,y,mode in (
                    (a,"","solo"),(b,"","solo"),(a,b,"growth"),(a,b,"joint"))]
                joint = group[-1]
                fired.update(joint["joints"])
                hits = [joint["joint_triggers"].get(k,0) for k in (key, b+">"+a)]
                assert sum(hits) == joint["joints"][pair]
                assert sum(hits) <= 10 and sum(hits)>0
                damage = [r["timeline"][-1][1] for r in group]
                entry["runs"].append([targets,seed,*damage,*hits])
        entries.append(entry)
    assert fired == set(CAT["joints"])
    text = REPORT.read_text(encoding="utf8")
    head, sep, tail = text.partition(START)
    assert sep and "</script>" in tail
    # The published page doubles as a template. Retire the archive notice only after a full rerun.
    head = re.sub(r'<p id="archive">.*?</p>\n', '', head)
    method = ('각 행의 화살표는 첫 교체 방향입니다. 교체형은 처음에 바로 교체하고, 버프와 디버프는 한 번 명중한 뒤 교체했습니다. '
              '두 번째 순환부터는 반대 방향의 연계도 받기 위해 선행 무기로 한 번 명중했습니다. '
              '후속 무기는 한 번 이상 맞히고 꺼낸 지 2초가 지나거나 재장전할 때 교체했습니다. 저격총은 첫 명중 직후 교체했습니다. '
              '두 순서 모두 같은 합동 공격을 사용합니다. 마지막 열은 120초 동안 각 교체 순서에서 발동한 횟수의 평균입니다.')
    head, count = re.subn(r'<p id="method">.*?</p>', f'<p id="method">{method}</p>', head)
    assert count == 1
    data = json.dumps(entries, ensure_ascii=False, separators=(",",":")).replace("<", "\\u003c")
    REPORT.write_text(head+START+data+"</script>"+tail.split("</script>",1)[1], encoding="utf8")


if __name__ == "__main__":
    build(Path(sys.argv[1]))
