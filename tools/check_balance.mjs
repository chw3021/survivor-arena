// Run after tools/build_web.py. Compare the browser model and exported Godot baseline.
import assert from 'node:assert/strict';
import {test} from 'node:test';
import {readFileSync} from 'node:fs';
import {allocate, groupRows, timeline, reference} from '../site/balance/model.mjs';

const data = name => JSON.parse(readFileSync(new URL('../build/web/balance/' + name + '.json', import.meta.url)));
const waves = data('waves');
const {weapons} = data('weapons');
const build = [weapons.find(w => w.kind === 'main'), ...weapons.filter(w => w.kind === 'support').slice(0,4)];
const settings = {pickup:100, health:100, amount:100, efficiency:75, target:'multi', priority:'even', difficulty:'normal'};
const near = (a,b) => assert.ok(Math.abs(a-b) < 1e-6, a+' != '+b);

test('ten-minute schedule keeps the reference build close to its limit at the end', () => {
  assert.equal(waves.duration,600);
  assert.equal(waves.seconds,30);
  assert.equal(waves.midBossCount,9);
  const ref = ['assault_rifle','auto_turret','tesla_coil','bomb_support','combat_drone']
    .map(id => weapons.find(w => w.id === id));
  const onPace = timeline(waves, reference, ref);
  const behind = timeline(waves, {...reference, efficiency:30}, ref);
  const final = onPace.at(-1);
  assert.ok(final.level >= 60);
  // Avoid a single spike when the eighth boss arrives or in the final half-minute.
  const at = sec => onPace.find(r => r.start === sec).required;
  assert.ok(at(480) < at(450) * 1.4);
  for (const row of onPace.slice(-2)) {
    assert.ok(row.dps / row.required > 0.9 && row.dps / row.required < 1.15);
  }
  assert.ok(Math.abs(at(570) / at(540) - 1) < 0.05);
  assert.ok(behind.at(-1).level < 60 && behind.at(-1).dps < final.required);
  for (const [i,row] of onPace.entries()) {
    assert.equal(row.boss, Number(i > 0 && i % 2 === 0));
    near(row.hp,behind[i].hp);
    near(row.count,behind[i].count);
  }
});

test('card allocation respects individual caps and never double counts', () => {
  assert.deepEqual(allocate(1,5,'even'),[1,0,0,0,0]);
  assert.deepEqual(allocate(15,5,'primary'),[12,1,1,1,0]);
  for (const priority of ['even','primary']) {
    for (let slots=1;slots<=5;slots++) {
      for (let lv=1;lv<=90;lv++) {
        const ranks = allocate(lv,slots,priority);
        assert.ok(ranks.every(n => n>=0 && n<=12));
        assert.equal(ranks.reduce((a,b) => a+b),Math.min(lv,slots*12));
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
