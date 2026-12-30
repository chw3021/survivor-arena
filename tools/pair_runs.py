"""Run all 28 pairs with the normal player and isolated saves. Usage: python tools/pair_runs.py baseline 2"""
from pathlib import Path
import os, subprocess, sys, shutil, itertools, json, tempfile, time
from concurrent.futures import ThreadPoolExecutor
root = Path(__file__).resolve().parents[1]
os.chdir(root)
output = root/'build'/'pairs'/sys.argv[1]
output.mkdir(parents=True,exist_ok=True)
preview = root/'.godot'/'ui-preview'
preview.mkdir(parents=True,exist_ok=True)
weapons = [w['id'] for w in json.loads(Path('data/weapons.json').read_text(encoding='utf8')) if 'element_id' in w]
engine = shutil.which('godot')
pairs = list(itertools.combinations(weapons,2))
def run(task):
    n,(a,b) = task
    if len(sys.argv)>3 and not set(sys.argv[3:]).intersection((a,b)): return
    if n%2: a,b = b,a
    seed = 3021 + n*7919
    path = output/f'{seed}-{a}-{b}.json'
    if path.exists(): return
    start = time.time()
    with tempfile.TemporaryDirectory(dir=preview) as home:
        env = dict(os.environ, APPDATA=home, XDG_DATA_HOME=home)
        cmd = [engine,'--headless','--single-threaded','--fixed-fps','60','--path','.','--quit-after','48000','-s','res://tools/simulate_run.gd','--',str(seed),a,'mixed','precise','full','dual',b]
        proc = subprocess.run(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=1800)
    raw = proc.stdout.decode('utf8',errors='replace')
    path.with_suffix('.log').write_text(raw,encoding='utf8')
    if proc.returncode or 'ERROR:' in raw or 'RESULT ' not in raw: raise RuntimeError(path)
    res=json.loads(raw.split('RESULT ')[1].splitlines()[0])
    assert res['weapon']==a and res['second']==b
    path.write_text(json.dumps(res,ensure_ascii=False),encoding='utf8')
    print(path.stem, res['end'],res['won'], round(time.time()-start),flush=True)
with ThreadPoolExecutor(6) as pool:
    list(pool.map(run,itertools.product(range(int(os.environ.get("FIRST_PAIR_SEED",0)),int(sys.argv[2])),pairs)))
