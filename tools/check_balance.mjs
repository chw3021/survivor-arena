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

function inlineModule(html) {
  const source = html.match(/<script type="module">([\s\S]*?)<\/script>/)[1];
  assert.doesNotThrow(() => new Function('return (async () => {"use strict";' + source + '})'));
  return source;
}

test('class guide covers the complete 3×3 matrix and 28 unordered weapon pairs', () => {
  const {families, combos} = JSON.parse(readFileSync(new URL('../data/classes.json', import.meta.url)));
  const html = readFileSync(new URL('../build/web/docs/synergies.html', import.meta.url), 'utf8');
  inlineModule(html);
  const mains = weapons.filter(w => w.kind === 'main');
  assert.deepEqual(mains.map(w => w.id).sort(), Object.keys(families).sort());
  assert.equal(mains.length, 8);
  assert.equal(Object.keys(combos).length, 6);
  assert.doesNotMatch(html, /합동 공격|machine_gun|<!--(?:matrix|options|cards|families)-->/);
  for (const {id, name} of mains) {
    assert.equal(html.split(`<option value="${id}">${name} · ${families[id]}</option>`).length, 3);
  }
  const seen = new Set();
  for (const [key, combo] of Object.entries(combos)) {
    const article = html.split(`<article id="${key}">`)[1].split('</article>')[0];
    for (const field of ['name', 'skill', 'effect']) assert.ok(article.includes(combo[field]), key);
    const pairs = [...article.matchAll(/data-a="([^"]+)" data-b="([^"]+)"/g)];
    assert.ok(pairs.length);
    for (const [, a, b] of pairs) {
      assert.notEqual(a, b);
      assert.deepEqual([families[a], families[b]].sort(), [...combo.families].sort());
      const pair = [a, b].sort().join('+');
      assert.ok(!seen.has(pair), pair);
      seen.add(pair);
    }
  }
  assert.equal(seen.size, 28);
  const axes = [...new Set(Object.values(families))];
  const cells = [...html.matchAll(/<td><a href="#([^"]+)">([^<]+)<small>([^<]+)<\/small>/g)];
  assert.equal(cells.length, 9);
  for (const [i, [, key, name, skill]] of cells.entries()) {
    const row = axes[Math.floor(i/3)], col = axes[i%3], entry = combos[key];
    assert.deepEqual([row, col].sort(), [...entry.families].sort());
    assert.equal(name, entry.name);
    assert.equal(skill, entry.skill);
  }
});

test('joint combat report uses paired single, growth and joint trials for both target sets', () => {
  const html = readFileSync(new URL('../build/web/docs/joint-report.html', import.meta.url),'utf8');
  const rows = JSON.parse(html.match(/id="data">([^<]+)<\/script>/)[1]);
  const catalog = JSON.parse(readFileSync(new URL('../data/synergies.json',import.meta.url)));
  const list = Object.keys(catalog.combos).map(k=>k.split('>').map(w=>catalog.states[w].name).join('>'));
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
      if (w.kind==='main') assert.equal(count*new Set(list.map(run => run.weapon)).size,list.length);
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

test('ten-minute schedule applies the timed primary and bounded support upgrades', () => {
  assert.equal(waves.duration,600);
  assert.equal(waves.seconds,30);
  assert.equal(waves.midBossCount,9);
  const ref = ['assault_rifle','auto_turret','tesla_coil','bomb_support','combat_drone']
    .map(id => weapons.find(w => w.id === id));
  const onPace = timeline(waves, reference, ref);
  const behind = timeline(waves, {...reference, efficiency:30}, ref);
  const final = onPace.at(-1);
  assert.ok(final.level >= onPace[0].level && final.dps>0);
  assert.ok(onPace.find(r=>r.end===300).level <= 24);
  // Avoid a single spike when the eighth boss arrives or in the final half-minute.
  const at = sec => onPace.find(r => r.start === sec).required;
  assert.ok(at(480) < at(450) * 1.4);
  assert.ok(at(570) >= at(540) && at(570) / at(540) < 1.15);
  assert.ok(behind.at(-1).level <= final.level && behind.at(-1).dps < final.dps);
  for (const [i,row] of onPace.entries()) {
    assert.equal(row.boss, Number(i > 0 && i % 2 === 0));
    near(row.hp,behind[i].hp);
    near(row.count,behind[i].count);
  }
});

test('every main and support has three measured upgrades, with separate timing and acquisition', () => {
  const rules = {...settings, efficiency:100};
  for (const w of weapons) {
    assert.equal(w.picks.length,3);
    for (const mode of ['single','multi']) {
      assert.ok(w.base[mode]>0);
      assert.equal(w[mode].length,3);
      if (w.kind==='main') {
        for (const [time,idx] of [[0,0],[89,0],[90,1],[239,1],[240,2]]) {
          near(power([w],1,rules,mode,time), w[mode][idx]);
        }
      } else {
        const main=build[0];
        for (let k=0;k<=3;k++) near(power([main,w],2+k,rules,mode),main[mode][0]+(k?w[mode][k-1]:w.base[mode]));
      }
    }
  }
});

test('support allocation respects caps and never spends level cards on timed upgrades', () => {
  assert.deepEqual(allocate(1,5,'even'),[2,0,0,0,0]);
  assert.deepEqual(allocate(6,5,'focus',90),[3,4,1,0,0]);
  for (const priority of ['even','focus']) for (let slots=1;slots<=5;slots++) for (let lv=1;lv<=90;lv++) {
    const ranks=allocate(lv,slots,priority,240);
    assert.equal(ranks[0],4);
    assert.ok(ranks.every(n=>n>=0 && n<=4));
    assert.equal(ranks.slice(1).reduce((a,b)=>a+b,0), Math.min(lv-1,(slots-1)*4));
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

test('live weapon guide and synergy picker share the exported arsenal and class grades', () => {
  const read = name => readFileSync(new URL('../build/web/docs/'+name+'.html',import.meta.url),'utf8');
  const payload = html => JSON.parse(html.match(/id="lab-data">([^<]+)<\/script>/)[1]);
  const arsenal = read('arsenal'), picker = read('synergies');
  inlineModule(arsenal);
  const lab = payload(arsenal), pair = payload(picker);
  const grades = ['silver','gold','prism'];
  assert.deepEqual(pair.weapons,lab.weapons);
  assert.deepEqual(pair.classes,lab.classes);
  assert.deepEqual(lab.tiers,['실버','골드','프리즘']);
  assert.deepEqual(Object.keys(lab.weapons).sort(),Object.keys(pair.families).sort());
  assert.deepEqual(Object.keys(lab.classes).sort(),Object.keys(pair.combos).sort());
  const ids = Object.values(lab.weapons).flatMap(w=>w.cards);
  assert.equal(ids.length,97);
  const tree = JSON.parse(readFileSync(new URL('../build/web/docs/meta-progress-data.json', import.meta.url),'utf8'));
  assert.equal(tree.weapons.length,8);
  assert.equal(tree.supports.length,10);
  assert.equal(Object.keys(tree.common).length,5);
  for (const w of tree.weapons) {
    const gun = lab.weapons[w.id];
    assert.deepEqual(grades.flatMap(t=>w.bands[t]),gun.cards.map(id=>lab.cards[id]));
    assert.equal(w.innate,gun.innate);
  }
  assert.deepEqual(tree.supports,lab.supports);
  assert.ok(tree.supports.every(s=>grades.every(t=>s.bands[t].length)));
  assert.deepEqual(ids.sort(),Object.keys(lab.cards).sort());
  assert.deepEqual(grades.map(g=>ids.filter(id=>lab.cards[id].tier===g).length),[33,32,32]);
  for (const w of Object.values(lab.weapons)) {
    assert.ok(w.name && w.innate && w.rest && w.move);
    assert.deepEqual(w.defaults.map(id=>lab.cards[id].tier),grades);
    assert.ok(w.defaults.every(id=>w.cards.includes(id)));
    for (const id of w.cards) {
      const card = lab.cards[id];
      assert.ok(card.name && card.desc && typeof card.unlock==='string',id);
    }
  }
  for (const [key,effects] of Object.entries(pair.classes)) {
    const article = picker.split(`<article id="${key}">`)[1].split('</article>')[0];
    assert.equal(effects.length,3);
    effects.forEach((effect,i)=>assert.ok(article.includes(`<dt>${lab.tiers[i]}</dt><dd>${effect}</dd>`),key));
  }
  assert.ok(picker.includes('직전 무기로 명중한 뒤 2초'));
  assert.ok(!picker.includes('<!--grades-->'));
});

test('shared navigation, correct active category and versioned styles on every guide', () => {
  const root = new URL('../build/web/', import.meta.url);
  const buildId = readFileSync(new URL('BUILD_ID.txt',root),'utf8').match(/cache-bust=([^\s]+)/)[1];
  const guide = ['docs/index.html','docs/arsenal.html','docs/synergies.html','docs/arsenal-waves.html',
    'docs/arsenal-balance.html','docs/monsters.html','docs/meta-progress-flow.html','balance/index.html','docs/elemental-combat-plan.html','docs/synergy-balance.html'];
  const labels = ['게임 가이드','무기·증강 도감','무기 시너지','실전 자동전투','고정 표적 DPS','몬스터 도감','장비 성장','일반 전투 분석','전투 개편안','이전 실험'];
  const reports = ['balance/battles.html','docs/synergy-balance-archive.html','docs/joint-report.html','docs/synergy-growth.html','docs/synergy-report.html'];
  const all = [...guide,...reports];
  for (const page of ['index.html',...all]) {
    const file = new URL(page,root);
    const html = readFileSync(file,'utf8');
    assert.ok(html.includes('guide.css?v='+buildId),page);
    const nav = html.match(/<nav class="arena-links"[^>]*>(.*?)<\/nav>/s)[1];
    const links = [...nav.matchAll(/<a href="([^"]+)"([^>]*)>/g)];
    assert.deepEqual(links.map(m=>new URL(m[1],file).href),guide.map(path=>new URL(path+'?v='+buildId,root).href),page);
    assert.deepEqual([...nav.matchAll(/>([^<]+)<\/a>/g)].map(m=>m[1]),labels,page);
    if (page==='index.html') {
      assert.equal(html.match(/<div class="links">(.*?)<\/div>/s)[1].trim(),nav.trim());
    }
    if (page==='docs/elemental-combat-plan.html') {
      assert.match(html, /<h1[^>]*>Survivor Arena 전투 개편 기획 초안<\/h1>/);
      assert.match(html, /휴식 웨이브/);
      for (const [,id] of html.matchAll(/href="#([^"]+)"/g)) assert.ok(html.includes('id="'+id+'"'),id);
    }
    const active = links.filter(m=>m[2].includes('aria-current="page"'));
    const index = reports.includes(page) ? guide.length-1 : guide.indexOf(page);
    assert.deepEqual(active,index===-1 ? [] : [links[index]],page);
    assert.ok(html.includes('play.html?v='+buildId),page);
    assert.ok(!html.includes('<!--arena-'),page);
    assert.doesNotMatch(html,/href="\.\.?\/[\w./-]+\.html["#]/,page);
    if (page!=='index.html') assert.ok(html.includes('class="arena-footer"'),page);
    if ((reports.includes(page) && page.startsWith('docs/')) || ['docs/arsenal-waves.html','docs/arsenal-balance.html'].includes(page)) {
      assert.ok(html.includes('report.css?v='+buildId),page);
    }
  }
});

test('wave report matches the exported 8 base builds and 528 complete card sets in each window', () => {
  const read = path => readFileSync(new URL(path,import.meta.url),'utf8');
  const html = read('../build/web/docs/arsenal-waves.html');
  inlineModule(html);
  const data = JSON.parse(html.match(/id="trial-data">([^<]+)<\/script>/)[1]);
  assert.deepEqual(data,JSON.parse(read('../site/docs/arsenal-waves.json')));
  const previous = JSON.parse(read('../site/docs/arsenal-balance.json'));
  const plans = previous.rows.filter(r=>r.scenario==='near' && (r.cards.every(Boolean) || !r.cards.some(Boolean)));
  assert.equal(plans.length,536);
  assert.deepEqual(data.weapons,previous.weapons);
  assert.deepEqual(data.cards,previous.cards);
  assert.ok(Object.keys(data.cards).every(id=>data.descriptions[id]?.length>0));
  const key = r=>[r.weapon,...r.cards].join('/');
  const triggers = ['lab:ft_chain','lab:gl_chain','lab:emp_recover'];
  const scenarios = Object.keys(data.scenarios);
  assert.deepEqual(scenarios,['mid','late']);
  assert.equal(data.rows.length,plans.length*scenarios.length);
  assert.equal(data.validation.length,64);
  assert.equal(data.mode,'main');
  assert.deepEqual(data.campaign.map(r=>r.weapon).sort(),Object.keys(data.weapons).sort());
  for (const run of data.campaign) {
    assert.ok(run.picks>0 && run.level>0 && run.end>0 && run.moveShots+run.restShots>0);
    assert.ok(!run.second || (data.weapons[run.second] && data.classes[run.role]));
    assert.ok(run.won || !run.alive || run.end>=770);
  }
  assert.equal(data.pairs.length,112);
  assert.equal(new Set(data.pairs.map(r=>[r.weapon,r.second,r.scenario].join('/'))).size,112);
  assert.equal(Object.keys(data.classes).length,6);
  for (const r of data.pairs) {
    assert.ok(r.weapon!==r.second && data.weapons[r.weapon] && data.weapons[r.second]);
    assert.ok(scenarios.includes(r.scenario) && data.classes[r.result.job]);
    assert.ok(r.cards.concat(r.other).every(id=>data.cards[id]));
    assert.ok(Number.isInteger(r.result.activations) && r.result.activations>=0);
  }
  for (const job in data.classes) assert.ok(data.pairs.some(r=>r.result.job===job && r.result.activations>0));
  for (const wid in data.weapons) {
    const sample = data.validation.filter(r=>r.weapon===wid);
    assert.equal(sample.length,8);
    assert.equal(new Set(sample.map(key)).size,4);
    assert.equal(new Set(sample.map(row=>row.seed)).size,2);
    assert.equal(new Set(sample.map(row=>key(row)+'/'+row.seed)).size,8);
  }
  for (const name of scenarios) {
    const rows = data.rows.filter(r=>r.scenario===name);
    assert.deepEqual(rows.map(key).sort(),plans.map(key).sort());
    assert.equal(new Set(rows.map(r=>r.seed)).size,1);
    for (const version of ['before','after']) {
      for (const row of rows) {
        const s = row[version];
        assert.ok([0,1].includes(s.alive) && s.time>0 && s.time<=data.seconds);
        if (s.alive) assert.equal(s.time,data.seconds);
        assert.ok(s.move>=0 && s.move<=s.time && s.taken>=0 && s.damage>=0);
        assert.ok([s.kills,s.procs,s.moveShots,s.restShots,s.dashes].every(n=>Number.isInteger(n)&&n>=0));
        if (s.procs) assert.ok(row.cards.some(id=>triggers.includes(id)) && s.kills>0);
      }
      for (const card of triggers) assert.ok(rows.some(r=>r.cards.includes(card) && r[version].procs>0), card);
      for (const wid in data.weapons) {
        const stats = rows.filter(r=>r.weapon===wid).map(r=>r[version]);
        assert.ok(stats.some(s=>s.moveShots && s.restShots && s.dashes),wid);
      }
    }
  }
});

test('lab report covers every optional slot, stance and target layout on the same builds', () => {
  const html = readFileSync(new URL('../build/web/docs/arsenal-balance.html', import.meta.url),'utf8');
  const lab = JSON.parse(html.match(/id="trial-data">([^<]+)<\/script>/)[1]);
  assert.equal(Object.keys(lab.cards).length,97);
  assert.equal(Object.keys(lab.weapons).length,8);
  assert.deepEqual(Object.keys(lab.scenarios),['near','mid','group']);
  assert.equal(lab.rows.length,3075);
  const ids = new Set();
  for (const weapon of Object.keys(lab.weapons)) {
    const builds = new Set();
    const slots = [new Set(),new Set(),new Set()];
    for (const row of lab.rows.filter(r=>r.weapon===weapon)) {
      assert.ok(Object.hasOwn(lab.scenarios,row.scenario));
      assert.equal(row.cards.length,3);
      row.cards.forEach((card,i)=>{
        if (card) {
          assert.ok(lab.cards[card]);
          ids.add(card);
        }
        slots[i].add(card);
      });
      builds.add([row.scenario,...row.cards].join('/'));
      for (const pair of [row.before,row.after]) {
        assert.equal(pair.length,2);
        assert.ok(pair.every(x=>Number.isFinite(x) && x>0));
      }
    }
    const silver = weapon==='assault_rifle' ? 6 : 5;
    assert.deepEqual(slots.map(s=>s.size),[silver,5,5]);
    assert.ok(slots.every(s=>s.has('')));
    assert.equal(builds.size,silver*5*5*3);
  }
  assert.equal(ids.size,97);
  for (const rest of Object.keys(lab.weapons)) {
    const partners = lab.pairs.dps[rest];
    assert.equal(Object.keys(partners).length,7);
    for (const [move,damage] of Object.entries(partners)) {
      assert.ok(move!==rest && lab.weapons[move]);
      assert.equal(damage.length,3);
      assert.ok(damage.every(x=>Number.isFinite(x) && x>0));
    }
  }
});

test('the archived experiments keep their original three data sets', () => {
  const read = file => readFileSync(new URL(file,import.meta.url),'utf8');
  const archive = JSON.parse(read('../site/docs/synergy-balance-archive.json'));
  const page = read('../build/web/docs/synergy-balance-archive.html');
  assert.deepEqual(JSON.parse(page.match(/id="trial-data">([^<]+)<\/script>/)[1]),archive);
  assert.ok(page.includes('id="archive"'));
  inlineModule(page);
  for (const phase of ['before','after','equal']) {
    const rows=archive[phase];
    assert.equal(rows.length,972);
    assert.equal(new Set(rows.map(r=>[r.seed,r.n,r.a,r.b].join('/'))).size,972);
  }
});

test('archived unified joint attacks compare every pair in both orders with matched solo controls', () => {
  const read = file => readFileSync(new URL(file,import.meta.url),'utf8');
  const catalog = JSON.parse(read('../data/synergies.json'));
  const report = JSON.parse(read('../site/docs/synergy-balance.json'));
  const page = read('../build/web/docs/synergy-balance.html');
  assert.deepEqual(JSON.parse(page.match(/id="trial-data">([^<]+)<\/script>/)[1]),report);
  inlineModule(page);
  assert.deepEqual(report.train,[1701,4591,7639,9151]);
  assert.deepEqual(report.validation,[11311,15497]);
  assert.equal(report.seconds,60);
  const weapons=Object.keys(catalog.states);
  assert.deepEqual(Object.keys(report.weapons),weapons);
  assert.ok(!('groups' in catalog));
  assert.ok(!('effects' in report));
  assert.ok(page.includes('./synergy-balance-archive.html'));
  for (const state of Object.values(catalog.states)){
    assert.ok(!('group' in state));
  }
  const controls=new Map();
  for (const phase of ['before','after']) {
    const rows=report[phase];
    assert.equal(rows.length,1944,phase);
    const byKey=new Map(rows.map(r=>[[r.rotation,r.seed,r.n,r.a,r.b].join('/'),r]));
    assert.equal(byKey.size,rows.length,phase);
    for (const seed of [...report.train,...report.validation]) for(const n of [1,5]) {
      for (const rotation of ['equal','equal-1s']) for (const a of weapons) for(const b of ['',...weapons]) {
        if(a===b)continue;
        const key=[rotation,seed,n,a,b].join('/');
        const r=byKey.get(key);
        assert.ok(r,phase+' '+key);
        assert.equal(r.damage.length,12);
        assert.equal(r.free.length,12);
        assert.ok(r.damage.every(d=>Number.isFinite(d)&&d>=0));
        assert.ok(r.free.every((f,i)=>Number.isInteger(f)&&f>=0&&f<=i+2&&(!i||r.free[i-1]<=f)));
        assert.ok([r.forward,r.reverse,r.joint].every(v=>Number.isInteger(v)&&v>=0),key);
        assert.ok(r.joint<=5,key);
        assert.deepEqual(r.held,b ? [1800,1800] : [3600,0],key);
        assert.equal(r.swaps,b ? (rotation==='equal'?29:59) : 0,key);
        assert.ok(r.forward<=Math.ceil(r.swaps/2)&&r.reverse<=Math.floor(r.swaps/2),key);
        assert.ok(3*r.joint<=r.forward+r.reverse,key);
        assert.ok(Number.isFinite(r.jointDamage)&&r.jointDamage>=0&&r.jointDamage<=r.damage.reduce((x,y)=>x+y,0)+0.01,key);
        if (!r.joint) assert.equal(r.jointDamage,0,key);
        if (!b) {
          assert.ok(!r.forward&&!r.reverse&&!r.joint&&r.free.every(f=>!f),key);
          // The changes to Lucky 7 also affect the solo assault rifle.
          const solo=[a==='assault_rifle'?phase:'both',seed,n,a].join('/');
          if (controls.has(solo)) assert.deepEqual(r.damage,controls.get(solo),key);
          else controls.set(solo,r.damage);
        }
      }
    }
  }
});
