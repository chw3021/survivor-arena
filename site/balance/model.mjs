// Reference assumptions for the simulator and the offline weapon sweep.
export const reference = Object.freeze({
  difficulty: 'normal', pickup: 90, efficiency: 55, target: 'multi',
  priority: 'even', health: 100, amount: 100
});

// Single primary. Silver is chosen at acquisition, gold at 90 s and prism at 240 s.
// Support slots consume one level each for acquisition and for each of three traits.
export function allocate(level, slots, priority, seconds = 0) {
  const result = Array(slots).fill(0);
  if (!slots || level < 1) return result;
  result[0] = 2 + Number(seconds >= 90) + Number(seconds >= 240);
  for (let i=0; i<Math.min(level-1,4*(slots-1)); i++) {
    const slot = priority==='focus' ? Math.floor(i/4) : i%(slots-1);
    result[1+slot]++;
  }
  return result;
}

export function power(build, level, settings, target, seconds = 0) {
  const ranks = allocate(level, build.length, settings.priority, seconds);
  const dps = build.reduce((sum, item, i) => {
    const cards = ranks[i];
    if (cards === 0) return sum;
    return sum + (cards === 1 ? item.base[target] : item[target][cards - 2]);
  }, 0);
  return dps * settings.efficiency / 100;
}

// With a build, XP is limited by the share of newly arrived HP that can be
// cleared in the interval. No banked damage or enemy backlog between intervals.
export function timeline(data, settings, build = null) {
  const mode = data.modes.find(m => m.id === (settings.difficulty === 'normal' ? 'normal' : 'ascended'));
  const amount = build ? settings.amount / 100 : 1;
  const health = build ? settings.health / 100 : 1;
  let level = 1, progress = 0, total = 0;
  return mode.rows.map(row => {
    const normal = row.normal * amount;
    const elite = row.elite * amount;
    const count = normal + elite + row.boss;
    const hp = ((row.hp - row.bossHp) * amount + row.bossHp) * health;
    const required = hp / data.seconds;
    let xp = 0, dps = 0, cleared = 0, remaining = 1;
    while (remaining > 1e-10) {
      const drop = data.drops[level - 1];
      const potential = normal * drop.normal + elite * drop.elite + row.boss * drop.boss;
      const attack = build ? power(build, level, settings, settings.target, row.start) : 0;
      const share = build && required ? Math.min(1, attack / required) : 1;
      const rate = potential * data.xpMul * settings.pickup / 100 * share;
      const need = data.costs[level - 1] - progress;
      const next = rate * remaining >= need;
      const fraction = next ? need / rate : remaining;
      const gain = next ? need : fraction * rate;
      dps += fraction * attack;
      cleared += fraction * share * count;
      xp += gain;
      if (!next) {
        progress += gain;
        break;
      }
      remaining -= fraction;
      progress = 0;
      level++;
    }
    total += xp;
    return {start: row.start, end: row.start + data.seconds, count, normal, elite, boss: row.boss,
      bossName: row.bossName, bossHp: row.bossHp * health, hp, required, xp, level, total, dps, cleared};
  });
}

export function groupRows(rows, seconds) {
  const size = seconds / (rows[0].end - rows[0].start);
  const result = [];
  for (let i = 0; i < rows.length; i += size) {
    const slice = rows.slice(i, i + size);
    const last = slice[slice.length - 1];
    const r = {start: slice[0].start, end: last.end, total: last.total, level: last.level,
      bossName: slice.map(s => s.bossName).filter(Boolean).join(' · ')};
    for (const key of ['count', 'normal', 'elite', 'boss', 'bossHp', 'hp', 'xp', 'dps', 'cleared']) {
      r[key] = slice.reduce((sum, x) => sum + x[key], 0);
    }
    const duration = r.end - r.start;
    r.dps /= slice.length;
    r.required = r.hp / duration;
    r.perMinute = r.xp * 60 / duration;
    r.coverage = r.dps / r.required;
    r.avgHp = r.hp / r.count;
    // Hold the boss fixed when solving for the number of non-boss enemies.
    const mobHp = r.hp - r.bossHp;
    r.targetCount = mobHp ? Math.max(0, r.dps * duration - r.bossHp) * (r.count - r.boss) / mobHp : 0;
    r.targetHp = r.dps * duration / r.count;
    result.push(r);
  }
  return result;
}
