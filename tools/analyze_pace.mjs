// node tools/analyze_pace.mjs [waves.json] [weapons.json]
import {readFileSync} from 'node:fs';
import {power, reference as settings, timeline} from '../site/balance/model.mjs';

const read = (file, name) => JSON.parse(readFileSync(
  file ?? new URL(`../build/web/balance/${name}.json`, import.meta.url), 'utf8'));
const waves = read(process.argv[2], 'waves');
const {weapons} = read(process.argv[3], 'weapons');

// Keep catalog order when distributing the last few cards of a round.
function combinations(items, count) {
  if (!count) return [[]];
  return items.flatMap((item, i) =>
    combinations(items.slice(i + 1), count - 1).map(rest => [item, ...rest]));
}

const mains = weapons.filter(w => w.kind === 'main');
const sets = combinations(weapons.filter(w => w.kind === 'support'), 4);
const builds = mains.flatMap(main => sets.map(set => [main, ...set]));
if (!builds.length) throw new Error('주무기 1개와 지원무기 4개 이상이 필요해.');

const full = timeline(waves, settings);
const intervals = full.map(() => ({levels: [], simulated: [], reference: []}));
for (const build of builds) {
  const run = timeline(waves, settings, build);
  let startDps = power(build, 1, settings, settings.target);
  for (const [i, row] of run.entries()) {
    const endDps = power(build, full[i].level, settings, settings.target);
    intervals[i].levels.push(row.level);
    intervals[i].simulated.push(row.dps);
    intervals[i].reference.push((startDps + endDps) / 2);
    startDps = endDps;
  }
}

function quantile(sorted, p) {
  const index = (sorted.length - 1) * p;
  const lo = Math.floor(index);
  return sorted[lo] + (sorted[Math.ceil(index)] - sorted[lo]) * (index - lo);
}

const ascending = (a, b) => a - b;
function distribution(values, required) {
  values.sort(ascending);
  const dps = [0.1, 0.25, 0.5, 0.75, 0.9].map(p => quantile(values, p).toFixed(1));
  const below = values.filter(v => v < required).length;
  return [...dps, (100 * below / values.length).toFixed(1)];
}

console.log(`# 일반 · 4표적 · XP 회수 ${settings.pickup}% · 효율 ${settings.efficiency}% · 균등 강화 · 지원무기 목록 순 · ${builds.length}조합`);
console.log('# P는 처치량에 따른 XP 감소를 반영한 시간 가중 DPS, F는 전량 처치 시 시작·종료 DPS 평균');
console.log('# Lv50은 구간 종료 레벨 중앙값, LvFull은 전량 처치 시 종료 레벨, 미달률은 필요 DPS보다 낮은 조합 비율');
console.log(['start_s', 'end_s', 'need', 'Lv50', 'LvFull',
  'P10', 'P25', 'P50', 'P75', 'P90', '미달%', 'F10', 'F25', 'F50', 'F75', 'F90', 'F미달%'].join('\t'));
for (const [i, row] of full.entries()) {
  const {levels, simulated, reference} = intervals[i];
  console.log([row.start, row.end, row.required.toFixed(1), quantile(levels.sort(ascending), 0.5), row.level,
    ...distribution(simulated, row.required), ...distribution(reference, row.required)].join('\t'));
}
