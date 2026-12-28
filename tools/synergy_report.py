"""Build the standalone Korean combat report.

Run tools/measure_synergy.py before.jsonl in the baseline checkout, with
measure_synergy.py, measure_synergy.gd and synergy_off.gd copied from this
revision. Run it again for after.jsonl and with --priority for focus.jsonl.
Each checkout needs a Godot import first. Generate the final report with
python tools/synergy_report.py before.jsonl after.jsonl focus.jsonl report.html.
"""
import argparse
import json
from collections import defaultdict
from pathlib import Path
from statistics import mean, median

ROOT = Path(__file__).resolve().parents[1]
CAT = json.loads((ROOT / "data/synergies.json").read_text(encoding="utf8"))


def read(file):
    d = {}
    for row in map(json.loads, file.read_text(encoding="utf8").splitlines()):
        key = tuple(row[k] for k in ("a", "b", "mode", "picks", "targets", "seed"))
        if key in d or row["seconds"] != 30 or not row["dps"] > 0:
            raise ValueError(f"Check result {key}")
        d[key] = row
    return d


def compare(before, after):
    if before.keys() != after.keys():
        raise ValueError("Unmatched trials")
    result = []
    for pair, desc in CAT["combos"].items():
        a,b = pair.split(">")
        for n in (1, 5):
            for q in (0, 4, 8):
                for seed in (1701, 4591):
                    def single(w, picks):
                        key = (w, "", "single", picks, n, seed)
                        assert before[key]["dps"] == after[key]["dps"]
                        return before[key]["dps"]

                    def run(data, mode):
                        r = data[a,b,mode,q,n,seed]
                        if mode != "off" and not r["forward"]:
                            raise ValueError(f"Missing link {pair} {q} {seed} {n}")
                        return r

                    cap = min(q*2+1, 12)
                    row = [single(a,q), single(b,q), max(single(a,cap),single(b,cap)), run(before,"off")["dps"]]
                    assert row[-1] == run(after, "off")["dps"]
                    for d in [before,after]:
                        both = run(d, "both")
                        row.extend([both["dps"], run(d, "forward")["dps"],both["forward"],both["reverse"]])
                    result.append([desc["id"],n,q,seed,*row])
    return result


def compare_priority(d):
    rows = []
    for pair, desc in CAT["combos"].items():
        a, b = pair.split(">")
        for n in (1, 5):
            for seed in (1701, 4591):
                row = d[a, b, "priority", 0, n, seed]
                if not row["forward"]:
                    raise ValueError(f"Missing link {pair} {seed} {n}")
                values = [d[w, "", "single", 10, n, seed]["dps"] for w in (a, b)]
                rows.append([desc["id"], n, seed, *values, row["dps"]])
    return rows


def summary(rows):
    for n in (1, 5):
        pairs = defaultdict(list)
        for row in rows:
            if row[1] == n:
                pairs[row[0]].append(row)
        for k in (8,12):
            def ratio(group, col=k):
                return mean(100*(r[col]/max(r[4:6])-1) for r in group)
            values = {key:ratio(group) for key,group in pairs.items()}
            order = sorted(values,key=values.get)
            print(n, k, "median",round(median(values.values()),1), "negative",sum(v<0 for v in values.values()),
                  "above 70",sum(v>70 for v in values.values()), [(i,round(values[i],1)) for i in order[:6]+order[-6:]])
            for q in (0,4,8):
                print("picks",q, "budget",round(median(mean(100*(r[k]/r[6]-1) for r in group if r[2]==q)
                         for group in pairs.values()),1))
            print("vs no link",round(median(mean(100*(r[k]/r[7]-1) for r in group) for group in pairs.values()),1))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("before", type=Path)
    ap.add_argument("after", type=Path)
    ap.add_argument("priority", type=Path)
    ap.add_argument("output", type=Path)
    args = ap.parse_args()
    rows = compare(read(args.before),read(args.after))
    summary(rows)
    data = dict(rows=rows, focus=compare_priority(read(args.priority)),
                pairs=[[c["id"],*[CAT["states"][w]["name"] for w in key.split(">")],c["name"],c["effect"]]
                                  for key,c in CAT["combos"].items()])
    template = Path(__file__).with_suffix(".html").read_text(encoding="utf8")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(template.replace("/*RESULTS*/",json.dumps(data,ensure_ascii=False).replace("<", "\\u003c")),encoding="utf8")


if __name__ == "__main__":
    main()
