"""Publish paired, equal-cost Godot samples for the live synergy comparison.

Run each revision with tools/measure_synergy.py --growth joint --seconds 60
--hp-cycles 12 --seeds 1701 4591 7639 9151 11311 15497. Use the same
measurement harness on both revisions (do not reload a newly acquired weapon).
"""
import argparse
import json
import math
from pathlib import Path
from statistics import mean, median

ROOT = Path(__file__).resolve().parents[1]
TRAIN = [1701, 4591, 7639, 9151]
VALIDATION = [11311, 15497]
SECONDS = 60
SOURCE = ROOT / "site/docs/synergy-balance.json"
NOTES = [
    "선행 무기 9종의 강화 수치를 후속 무기와 관계없이 각각 하나로 통일했습니다.",
    "첫 연계 명중 시 총기는 관통탄, 분사·광선은 둔화, 폭발은 여진을 한 번 발동합니다.",
    "이전 무기의 부족한 탄약 중 20%를 돌려주고 1발 미만은 이월합니다. 장전 중에는 전체 장전 시간의 20%를 단축합니다.",
    "충격파가 재사용 대기 중이더라도 연계 보상은 받을 수 있습니다.",
    "적 한 명에게 집중할 때와 여러 적을 맞힐 때를 나눠 일부 합동 공격의 피해 상한을 조정했습니다.",
    "자동화기의 탄창 번호를 무기별로 분리하고 럭키7의 강화탄 수를 원래 탄창 용량까지로 제한했습니다.",
    "교체하면 화염방사기의 고열 용해 중첩과 개틀링 가속이 초기화됩니다. 합동 공격의 탄막 폭풍 계산에는 측면 탄환의 실제 배율을 적용했습니다.",
]


def load_runs(path, weapons, revision):
    expected = {(a,b,n,seed) for a in weapons for b in ["",*weapons] if a!=b
                for n in (1,5) for seed in TRAIN+VALIDATION}
    results = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        row = json.loads(line)
        a, b = row["a"], row["b"]
        key = a,b,row["targets"],row["seed"]
        if (row["ruleset"] != revision or key not in expected or key in results or
                row["mode"] != ("joint" if b else "solo") or row["picks"] != 0 or
                row["seconds"] != SECONDS or row["hp_cycles"] != 12 or len(row["timeline"]) != 12):
            raise ValueError(f"Unexpected run {key} in {path}")
        damage, free = [], []
        prev = last = 0
        for i, (cost,total,bonus,left,right,xp) in enumerate(row["timeline"], 2):
            if (cost!=i or not last<=bonus<=cost or left+right+(2 if b else 1)!=cost+bonus or
                    not math.isfinite(total) or total<prev or (not b and (bonus or right or xp))):
                raise ValueError(f"Invalid card budget or damage {key}, step {i}")
            damage.append(round(total-prev,2))
            free.append(int(bonus))
            prev,last = total,bonus
        joint = sum(row.get("joints",{}).values())
        if (not math.isclose(prev/SECONDS,row["dps"],abs_tol=.006) or
                (b and not (row["forward"] and row["reverse"] and 0<joint<=5))):
            raise ValueError(f"Incomplete attacks {key}")
        results[key] = dict(a=a,b=b,n=row["targets"],seed=row["seed"],damage=damage,free=free,
                            forward=row["forward"],reverse=row["reverse"],joint=joint)
    if results.keys() != expected:
        raise ValueError(f"Missing {len(expected-results.keys())} trials from {path}")
    return [results[k] for k in sorted(results)]


def summary(data, phase, n, seeds):
    totals = {}
    for row in data[phase]:
        if row["n"] == n and row["seed"] in seeds:
            totals.setdefault((row["a"],row["b"]),[]).append(sum(row["damage"])/SECONDS)
    gain = sorted(((mean(values)/max(mean(totals[a,""]),mean(totals[b,""]))-1)*100,a,b)
                  for (a,b),values in totals.items() if b)
    values = [x for x,_,_ in gain]
    print(phase,n,len(seeds),"median/mean",round(median(values),2),round(mean(values),2),
          "wins",sum(v>0 for v in values),"tails",sum(v < -10 for v in values),
          sum(v>30 for v in values), "min",gain[0],"max",gain[-1])


def build(before,after):
    catalog = json.loads((ROOT/"data/synergies.json").read_text(encoding="utf-8"))
    states = catalog["states"]
    data = dict(seconds=SECONDS,train=TRAIN,validation=VALIDATION,notes=NOTES,
                weapons={k:v["name"] for k,v in states.items()},
                effects={k:dict(type=v["type"],state=v["state"],name=v["link"]["name"],
                                group=v["group"],reward=catalog["groups"][v["group"]]["name"])
                         for k,v in states.items()})
    data["before"] = load_runs(before,states,"swap-hit-v2")
    data["after"] = load_runs(after,states,"swap-group-v3")
    # One compact row per trial keeps later measurement diffs reviewable.
    encoder = json.JSONEncoder(ensure_ascii=False,allow_nan=False,separators=(",",":"))
    out = encoder.encode({k:v for k,v in data.items() if k not in ("before","after")})[:-1]
    for phase in ("before","after"):
        out += ',\n"'+phase+'":[\n'+',\n'.join(map(encoder.encode,data[phase]))+'\n]'
    SOURCE.write_text(out+"\n}\n",encoding="utf-8")
    for seeds in (TRAIN,VALIDATION,TRAIN+VALIDATION):
        for n in (1,5):
            for phase in ("before","after"):
                summary(data,phase,n,seeds)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    args = parser.parse_args()
    build(args.before,args.after)
