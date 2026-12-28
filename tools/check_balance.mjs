// Run after tools/build_web.py. Compare the browser model and exported Godot baseline.
import assert from 'node:assert/strict';
import {test} from 'node:test';
import {readFileSync} from 'node:fs';
import {allocate, groupRows, timeline, reference, power} from '../site/balance/model.mjs';

const data = name => JSON.parse(readFileSync(new URL('../build/web/balance/' + name + '.json', import.meta.url)));
const waves = data('waves');
const {weapons} = data('weapons');
const build = [weapons.find(w => w.kind === 'main'), ...weapons.filter(w => w.kind === 'support').slice(0,4)];
const settings = {pickup:100, health:100, amount:100, efficiency:75, target:'multi', priority:'even', difficulty:'normal'};
const near = (a,b) => assert.ok(Math.abs(a-b) < 1e-6, a+' != '+b);

test('published synergy guide lists every ordered pair and embeds the game catalog', () => {
  const catalog = JSON.parse(readFileSync(new URL('../data/synergies.json', import.meta.url)));
  const html = readFileSync(new URL('../build/web/docs/synergies.html', import.meta.url), 'utf8');
  const mains = weapons.filter(w => w.kind === 'main').map(w => w.id);
  const expected = mains.flatMap(a => mains.filter(b => a !== b).map(b => a + '>' + b));
  const rows = [...html.matchAll(/<tr data-a="([^"]+)" data-b="([^"]+)">/g)];
  assert.equal(expected.length, 72);
  assert.deepEqual(Object.keys(catalog.joints).sort(),expected.sort());
  assert.equal(new Set(Object.values(catalog.joints).map(j=>j.name)).size,36);
  for (const j of Object.values(catalog.joints)) {
    assert.ok(html.split('<script')[0].includes(j.effect));
    const cue = String(j.pair).padStart(2,'0');
    assert.ok(readFileSync(new URL('../build/web/docs/sfx/joint_'+cue+'.wav', import.meta.url)).length>10000);
  }
  assert.deepEqual(rows.map(([, a, b]) => a + '>' + b).sort(), expected.sort());
  assert.deepEqual(JSON.parse(html.match(/id="catalog">([^<]+)<\/script>/)[1]), catalog);
});

test('joint combat report uses paired single, growth and joint trials for both target sets', () => {
  const html = readFileSync(new URL('../build/web/docs/joint-report.html', import.meta.url),'utf8');
  const rows = JSON.parse(html.match(/id="data">([^<]+)<\/script>/)[1]);
  const catalog = JSON.parse(readFileSync(new URL('../data/synergies.json',import.meta.url)));
  const list = Object.keys(catalog.joints).map(k=>k.split('>').map(w=>catalog.states[w].name).join('>'));
  assert.deepEqual(rows.map(r=>r.order.join('>')).sort(), list.sort());
  const seen = new Set();
  for (const r of rows) {
    assert.deepEqual(r.runs.map(([n,seed])=>[n,seed]), [[1,1701],[1,4591],[5,1701],[5,4591]]);
    for (const [, ,a,b,base,total,fwd,back] of r.runs) {
      assert.ok(Math.min(a,b,base,total)>0 && total>=base);
      assert.ok(fwd+back>0 && fwd+back<=10);
      if(fwd) seen.add(r.order.join('>'));
      if(back) seen.add([...r.order].reverse().join('>'));
    }
  }
  assert.equal(seen.size,72);
});

test('link growth report covers every direction at equal card budgets', () => {
  const html = readFileSync(new URL('../build/web/docs/synergy-growth.html', import.meta.url), 'utf8');
  const {names, rows} = JSON.parse(html.match(/id="results">([^<]+)<\/script>/)[1]);
  assert.equal(Object.keys(names).length, 72);
  assert.equal(rows.length, 72 * 2 * 2);
  const seen = new Set();
  for (const [id, targets, seed, hits, , steps] of rows) {
    assert.ok(names[id] && [1,5].includes(targets) && [1701,4591].includes(seed) && hits>0);
    seen.add([id,targets,seed].join('/'));
    assert.equal(steps.length, 12);
    steps.forEach(([a,b,old,now,free,left,right,xp], i) => {
      assert.ok([a,b,old,now].every(x => x>0 && Number.isFinite(x)));
      assert.ok(free<=i+2 && xp>=6*free-1 && xp<=77);
      assert.equal(left+right, i+free);
    });
  }
  assert.equal(seen.size, rows.length);
});

test('battle comparison uses matched runs from every main and covers all supports', () => {
  const records = JSON.parse(readFileSync(new URL('../site/balance/battles.json', import.meta.url)));
  const runs = id => records.find(group => group.id === id).runs;
  const lineup = list => list.map(r => [r.seed, r.weapon, r.strategy, r.style, r.fresh]);
  const pre = runs('baseline'), post = runs('tuned');
  assert.deepEqual(lineup(pre),lineup(post));
  assert.equal(new Set(post.map(r=>r.seed)).size,post.length);
  for (const list of [pre,post]) {
    for (const w of weapons) {
      const count = list.filter(r=>w.kind==='main'?r.weapon===w.id:r.supports.includes(w.id)).length;
      assert.ok(count>=8, w.id);
      if (w.kind==='main') assert.equal(count*weapons.filter(item=>item.kind==='main').length,list.length);
    }
    for (const r of list) {
      assert.ok(r.won || !r.alive || r.end>=770);
      assert.equal(new Set(r.supports).size,r.supports.length);
      assert.ok(Object.values(r.damage).every(d=>d>=0 && Number.isFinite(d)));
      assert.ok(r.damage[r.weapon]>0 && r.choices.length>0);
      assert.ok(r.samples.every((s,i)=>s[0]===(i+1)*30 && s[9]>=0 && s[10]>=0));
    }
  }
});

test('ten-minute schedule keeps the reference build close to its limit at the end', () => {
  assert.equal(waves.duration,600);
  assert.equal(waves.seconds,30);
  assert.equal(waves.midBossCount,9);
  const ref = ['assault_rifle','auto_turret','tesla_coil','bomb_support','combat_drone']
    .map(id => weapons.find(w => w.id === id));
  const onPace = timeline(waves, reference, ref);
  const behind = timeline(waves, {...reference, efficiency:30}, ref);
  const final = onPace.at(-1);
  // Acquisition costs one card per slot. The first prism trait now needs 46 picks.
  assert.ok(final.level >= 46 && final.level <= 50);
  assert.ok(onPace.find(r=>r.end===300).level <= 24);
  // Avoid a single spike when the eighth boss arrives or in the final half-minute.
  const at = sec => onPace.find(r => r.start === sec).required;
  assert.ok(at(480) < at(450) * 1.4);
  for (const row of onPace.slice(-2)) {
    assert.ok(row.dps / row.required > 0.9 && row.dps / row.required < 1.15);
  }
  // At Lv. 46 the first evenly upgraded item gets its prism trait.
  assert.ok(at(570) >= at(540) && at(570) / at(540) < 1.15);
  assert.ok(behind.at(-1).level < 41 && behind.at(-1).dps < final.required);
  for (const [i,row] of onPace.entries()) {
    assert.equal(row.boss, Number(i > 0 && i % 2 === 0));
    near(row.hp,behind[i].hp);
    near(row.count,behind[i].count);
  }
});

test('acquisition has base damage and leaves all twelve upgrades available', () => {
  for (const w of weapons) {
    const rules = {...settings, efficiency:100};
    assert.ok(w.base.single>0 && w.base.multi>0);
    for (const mode of ['single','multi']) {
      near(power([w],1,rules,mode), w.base[mode]);
      near(power([w],2,rules,mode), w[mode][0]);
      near(power([w],13,rules,mode), w[mode][11]);
    }
  }
});

test('card allocation respects individual caps and never double counts', () => {
  assert.deepEqual(allocate(1,5,'even'),[1,0,0,0,0]);
  assert.deepEqual(allocate(15,5,'primary'),[13,1,1,0,0]);
  for (const priority of ['even','primary']) {
    for (let slots=1;slots<=5;slots++) {
      for (let lv=1;lv<=90;lv++) {
        const ranks = allocate(lv,slots,priority);
        assert.ok(ranks.every(n => n>=0 && n<=13));
        assert.equal(ranks.reduce((a,b) => a+b),Math.min(lv,slots*13));
      }
    }
  }
});

for (const mode of waves.modes) {
  test(mode.id + ' XP, levels and spawn pressure match Godot at every interval', () => {
    const baseline = timeline(waves,{...settings,difficulty:mode.id});
    assert.equal(baseline.length * waves.seconds,waves.duration);
    assert.equal(baseline.filter(r => r.boss).length,waves.midBossCount);
    baseline.forEach((r,i) => {
      const src = mode.rows[i];
      near(r.xp,src.xp);
      near(r.count,src.count);
      near(r.required,src.dps);
      assert.equal(r.level,src.level);
    });
    for (const seconds of [30,60,300]) {
      const grouped = groupRows(baseline,seconds);
      near(grouped.reduce((total,r) => total + r.xp,0),baseline.at(-1).total);
      assert.equal(grouped.at(-1).level,baseline.at(-1).level);
    }
  });
}

test('damage limited XP cannot exceed full clear XP, zero pickup stays at level one', () => {
  for (const amount of [25,100,200]) {
    const config = {...settings,amount};
    const full = timeline(waves,{...config, efficiency:1000000},build);
    const sim = timeline(waves,config,build);
    const empty = timeline(waves,{...config,pickup:0},build);
    sim.forEach((r,i) => {
      assert.ok(r.dps>0 && r.total <= full[i].total + 1e-6);
      assert.equal(empty[i].level,1);
      assert.equal(empty[i].total,0);
      assert.equal(r.bossHp,waves.modes[0].rows[i].bossHp);
    });
    for (const r of groupRows(sim,60)) {
      near(r.targetHp*r.count,r.dps*60);
      near(r.coverage*r.required,r.dps);
      assert.ok(Number.isFinite(r.targetCount) && r.targetCount>=0);
    }
  }
});

test('shared navigation, correct active category and versioned styles on every guide', () => {
  const root = new URL('../build/web/', import.meta.url);
  const buildId = readFileSync(new URL('BUILD_ID.txt',root),'utf8').match(/cache-bust=([^\s]+)/)[1];
  const guide = ['docs/index.html','docs/meta-progress-flow.html','docs/synergies.html','docs/monsters.html',
    'balance/index.html','balance/battles.html','docs/synergy-balance.html'];
  const reports = ['docs/joint-report.html','docs/synergy-growth.html','docs/synergy-report.html'];
  const all = [...guide,...reports];
  for (const page of ['index.html',...all]) {
    const file = new URL(page,root);
    const html = readFileSync(file,'utf8');
    assert.ok(html.includes('guide.css?v='+buildId),page);
    const nav = html.match(/<nav class="arena-links"[^>]*>(.*?)<\/nav>/s)[1];
    const links = [...nav.matchAll(/<a href="([^"]+)"([^>]*)>/g)];
    assert.deepEqual(links.map(m=>new URL(m[1],file).href),guide.map(path=>new URL(path,root).href),page);
    const active = links.filter(m=>m[2].includes('aria-current="page"'));
    const index = reports.includes(page) ? 6 : guide.indexOf(page);
    assert.deepEqual(active,index===-1 ? [] : [links[index]],page);
    assert.ok(html.includes('play.html?v='+buildId),page);
    assert.ok(!html.includes('<!--arena-'),page);
    if (page!=='index.html') assert.ok(html.includes('class="arena-footer"'),page);
    if (reports.includes(page)) assert.ok(html.includes('report.css?v='+buildId),page);
  }
});

test('single and dual builds have 12 matched card windows across both patches and all six seeds', () => {
  const read = file => readFileSync(new URL(file,import.meta.url),'utf8');
  const catalog = JSON.parse(read('../data/synergies.json'));
  const report = JSON.parse(read('../site/docs/synergy-balance.json'));
  const page = read('../build/web/docs/synergy-balance.html');
  const guide = read('../build/web/docs/synergies.html');
  assert.deepEqual(JSON.parse(page.match(/id="trial-data">([^<]+)<\/script>/)[1]),report);
  const source = page.match(/<script type="module">([\s\S]*?)<\/script>/)[1];
  assert.doesNotThrow(() => new Function('return (async () => {' + source + '})'));
  assert.deepEqual(report.train,[1701,4591,7639,9151]);
  assert.deepEqual(report.validation,[11311,15497]);
  assert.equal(report.seconds,60);
  const weapons=Object.keys(catalog.states);
  assert.deepEqual(Object.keys(report.weapons),weapons);
  assert.deepEqual(Object.values(catalog.groups).map(g=>g.name),['관통탄','둔화','여진']);
  for (const [id,state] of Object.entries(catalog.states)){
    assert.equal(report.effects[id].reward,catalog.groups[state.group].name);
    assert.equal(report.effects[id].name,state.link.name);
    assert.ok(guide.split('<script')[0].includes(state.link.effect));
  }
  for (const phase of ['before','after']) {
    const rows=report[phase];
    assert.equal(rows.length,972);
    const byKey=new Map(rows.map(r=>[[r.seed,r.n,r.a,r.b].join('/'),r]));
    for (const seed of [...report.train,...report.validation]) for(const n of [1,5]) {
      for (const a of weapons) for(const b of ['',...weapons]) {
        if(a===b)continue;
        const r=byKey.get([seed,n,a,b].join('/'));
        assert.equal(r.damage.length,12);
        assert.equal(r.free.length,12);
        assert.ok(r.damage.every(d=>Number.isFinite(d)&&d>=0));
        assert.ok(r.free.every((f,i)=>Number.isInteger(f)&&f>=0&&f<=i+2&&(!i||r.free[i-1]<=f)));
        if (!b) assert.ok(!r.forward&&!r.reverse&&!r.joint&&r.free.every(f=>!f));
        else assert.ok(r.forward>0&&r.reverse>0&&r.joint>0&&r.joint<=5);
      }
    }
  }
});
