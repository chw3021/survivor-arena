import {timeline, groupRows, power, allocate, reference} from './model.mjs?v=__BUILD__';
import {plot, palette, hideTip, resetCharts} from './charts.js?v=__BUILD__';

const $ = id => document.getElementById(id);
const paths = {
  target: 'M22 12H16M2 12H8M12 2V8M12 22V16M20 12A8 8 0 1 1 4 12A8 8 0 1 1 20 12M12 12h.1',
  gem: 'M2 9L7 3H17L22 9L12 21ZM2 9H22M12 21L8 9L12 3L16 9Z',
  tree: 'M9 3h6v5H9zM3 16h6v5H3zM15 16h6v5h-6zM12 8v4M6 16v-4h12v4',
  play: 'M6 4v16l14-8Z',
  swords: 'M3 3L8 4L18 15L15 18L4 8ZM13 20L20 13M17 17L21 21M14 7L17 4L21 3L20 7L17 10M4 13L11 20M3 21L9 15',
  info: 'M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12M12 11V17M12 7v.5',
  back: 'M20 12H4L11 5M4 12L11 19',
  table: 'M3 4H21V20H3ZM3 10H21M3 15H21M10 10V20M16 10V20',
  graph: 'M3 3V20H22M6 15L11 10L15 13L21 5',
  rank: 'M3 4H21V7H3ZM3 11H16V14H3ZM3 18H11V21H3Z',
  save: 'M12 3V15M7 10L12 15L17 10M4 15V20H20V15',
  close: 'M5 5L19 19M5 19L19 5',
  arrow: 'M6 9L12 15L18 9',
  down: 'M12 4V20M6 14L12 20L18 14',
  reset: 'M3 11a9 9 0 1 1 2 7M3 4v7h7',
  clock: 'M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12M12 6v6l4 2',
  gun: 'M2 6h20v5h-9l-2 4H8l-1 4H3l2-8H2zM8 15l1-4h4',
  layers: 'M2 7L12 2L22 7L12 12ZM2 12L12 17L22 12M2 17L12 22L22 17',
};
function icon(id) {
  return `<svg aria-hidden="true" viewBox="0 0 24 24" class="icon ${id}" fill="${id === 'play' ? 'currentColor' : 'none'}" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="${paths[id]}"/></svg>`;
}
document.querySelectorAll('[data-icon]').forEach(el => el.outerHTML = icon(el.dataset.icon));
const escape = value => String(value).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
const num = (v, digits = 0) => v.toLocaleString('ko-KR', {maximumFractionDigits: digits, minimumFractionDigits: digits});
const dps = v => num(v, 1);
const minute = s => Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0');
const interval = r => minute(r.start) + '–' + minute(r.end);
const range = Array.from({length: 12}, (_, i) => i + 1);
const tiers = ['실버', '골드', '프리즘'];
const gem = i => `<img alt="" width="19" height="19" src="gem_${['silver','gold','prism'][i]}.png">${tiers[i]}`;
const img = w => `<img alt="" class="weapon-icon" src="../docs/icons/${escape(w.icon)}">`;
const kindName = k => k === 'main' ? '주무기' : '지원무기';
const targetName = t => t === 'single' ? '단일 표적' : '4표적 합산';
const defaults = {
  kind: 'main', target: 'single', view: 'table', level: 12, order: -1, compare: [],
  difficulty: 'normal', seconds: 30, pickup: 100, metric: 'xp', display: 'graph',
  main: 'assault_rifle', support: ['auto_turret', 'tesla_coil', 'bomb_support', 'combat_drone'],
  priority: reference.priority, density: reference.target, efficiency: reference.efficiency,
  health: reference.health, amount: reference.amount, index: null
};
// Show full XP supply on the XP tab and use the reference build's recovery rate in combat.
const pickupByTab = {xp: defaults.pickup, sim: reference.pickup};
let state = {...defaults}, tab, arsenal, waves, rows, build, main, supports;
const weapon = id => arsenal.weapons.find(w => w.id === id);
const filtered = () => arsenal.weapons.filter(w => state.kind === 'all' || w.kind === state.kind);
const sorted = () => filtered().sort((a, b) => state.order * (a[state.target][state.level-1] - b[state.target][state.level-1]));
const download = `<button class="outline save" data-action="csv" title="CSV 다운로드">${icon('save')} CSV</button>`;
const reset = `<button class="link" data-action="reset">${icon('reset')}초기화</button>`;

function segments(key, choices, label) {
  return `<div class="segments ${key}" role="group" aria-label="${label}">${choices.map(([value, text, symbol]) =>
    `<button data-key="${key}" data-value="${value}" aria-pressed="${state[key] === value}">${symbol ? icon(symbol) : ''}${text}</button>`
  ).join('')}</div>`;
}
function select(key, options, label, symbol = '') {
  return `<label class="select">${symbol ? icon(symbol) : ''}<select data-key="${key}" aria-label="${label}">${options.map(([k, text]) =>
    `<option value="${k}" ${state[key] === k ? 'selected' : ''}>${escape(text)}</option>`
  ).join('')}</select>${icon('arrow')}</label>`;
}
function slider(key, label, min, max) {
  const val = state[key];
  return `<label class="slider">${label}<output id="${key}">${val}%</output>
    <input type="range" aria-label="${label}" min="${min}" max="${max}" value="${val}" step="5" data-key="${key}"></label>`;
}
function weaponTable() {
  const list = sorted(), key = state.target, max = Math.max(...list.flatMap(w => w[key]));
  const headers = range.map(l => {
    const current = state.level === l;
    const order = current ? (state.order === 1 ? 'ascending' : 'descending') : 'none';
    return `<th scope="col" aria-sort="${order}"><button data-action="sort" data-level="${l}" title="Lv.${l} DPS 순으로 정렬">Lv.${l}${current ? icon('down') : ''}</button></th>`;
  }).join('');
  const body = list.map(w => `<tr data-id="${w.id}"><th scope="row"><button data-action="inspect" data-id="${w.id}">${img(w)}${escape(w.name)}</button></th>${
    w[key].map((v,i) => `<td title="${escape(w.picks[i])} · ${dps(v)} DPS"><span>${dps(v)}</span><i style="--fill:${v / max * 100}%"></i></td>`).join('')
  }</tr>`).join('');
  return `<div class="tier-jump" role="group" aria-label="등급으로 이동">${tiers.map((t,i) =>
    `<button class="t${i}" data-action="jump" data-tier="${i}" aria-pressed="${i===0}">${gem(i)}</button>`).join('')}</div>
    <div class="scroll" tabindex="0" role="region" aria-label="무기 레벨별 DPS 표">
    <table class="weapons"><thead><tr><th rowspan="2" scope="col">무기명</th>${tiers.map((t,i) =>
      `<th scope="colgroup" colspan="4" class="tier t${i}"><span>${gem(i)}</span></th>`).join('')}</tr>
    <tr>${headers}</tr></thead><tbody>${body}</tbody></table></div>
    <div class="caption">${icon('info')}<span>무기 선택 시 강화 카드와 표적별 DPS 비교 · 레벨 선택 시 해당 열 기준으로 정렬</span></div>`;
}
function rankChart() {
  const list = sorted().sort((a,b) => b[state.target][state.level - 1] - a[state.target][state.level - 1]);
  const best = list[0][state.target][state.level - 1];
  return `<div class="inside"><div class="title-row"><h2>Lv.${state.level} DPS 순위</h2>${select('level',range.map(v => [v, 'Lv.' + v + ' · ' + tiers[Math.floor((v-1)/4)]]),'비교 레벨')}</div>
    ${list.map((w,i) => {
      const v = w[state.target][state.level - 1];
      return `<button class="rank-row" data-action="inspect" data-id="${w.id}"><b>${i+1}</b>${img(w)}<span>${escape(w.name)}</span>
        <span class="track"><span style="width:${100 * v / best}%"></span></span><strong>${dps(v)}</strong></button>`;
    }).join('')}</div>`;
}
function compareGraph() {
  const list = sorted();
  if (!state.compare.length) state.compare = list.slice(0, 4).map(w => w.id);
  return `<div class="inside"><div class="title-row"><h2>레벨별 DPS 추이</h2><span class="muted">최대 6종 비교</span></div>
    <div class="compare-plot"><div id="plot" class="chart"></div><div class="picker">
      ${list.map(w => toggleWeapon(w, state.compare, 6, 'compare')).join('')}
    </div></div></div>`;
}
function toggleWeapon(w, list, limit, action) {
  const i = list.indexOf(w.id);
  return `<button data-action="${action}" data-id="${w.id}" class="toggle" aria-pressed="${i >= 0}" style="--color:${palette[i] || 'transparent'}"
    ${(i === -1 && list.length >= limit) || (action === 'compare' && i >= 0 && list.length === 1) ? 'disabled' : ''}>
    <i></i>${img(w)}${escape(w.name)}</button>`;
}
function renderWeapons() {
  $('panel').innerHTML = `<div class="controls">
    ${segments('kind', [['main', '주무기'], ['support','지원무기'], ['all', '전체']], '장비 종류')}
    ${select('target',[['single','단일 표적'],['multi','4표적 합산']],'표적 조건','target')}
    <div class="grow"></div>
    ${segments('view', [['table','표','table'],['graph','그래프','graph'],['rank','순위','rank']], '보기 방식')}
    ${download}
  </div>
  <div class="card">${state.view === 'table' ? weaponTable() : state.view === 'rank' ? rankChart() : compareGraph()}</div>
  <div class="notes"><span>사격장 표적 · ${arsenal.seconds}초 평균 DPS · 기준 빌드</span>
    <span class="starter">${img(arsenal.starter)}강화 불가 · ${escape(arsenal.starter.name)} <b>${dps(arsenal.starter[state.target][0])} DPS</b></span></div>`;
  resetCharts();
  if (state.view === 'table') {
    const box = document.querySelector('.scroll');
    box.onscroll = () => {
      const centered = box.scrollLeft + (box.clientWidth - box.querySelector('th').offsetWidth) / 2;
      const index = Math.floor(centered / box.querySelector('.tier').offsetWidth);
      document.querySelectorAll('.tier-jump button').forEach((b,i) => b.setAttribute('aria-pressed',i === index));
    };
  }
  if (state.view === 'graph') {
    const series = state.compare.map((id, i) => ({label:weapon(id).name, color:palette[i], values:weapon(id)[state.target]}));
    levelChart($('plot'), series);
  }
}
function levelChart(el, series) {
  plot(el, {labels: range.map(i => 'Lv.' + i), title: '레벨별 DPS', series, unit: 'DPS',
    tips: i => `<b>Lv.${i+1} · ${tiers[Math.floor(i/4)]}</b>` + series.map(s => tipLine(escape(s.label), dps(s.values[i]), s.color)).join('')});
}
function tipLine(label, value, color = '#d4d1e0') {
  return `<div><span style="color:${color}">${label}</span><b>${value}</b></div>`;
}

const simSettings = () => ({...state, target: state.density});
function renderTime() {
  const sim = tab === 'sim';
  const settings = `<div class="builder card">
    <div class="conditions">
      <div class="chosen"><span>주무기</span>${select('main',main.map(w => [w.id,w.name]),'주무기')}
        ${select('priority',[['even','균등 강화'],['primary','주무기 우선']],'강화 순서')}</div>
      <div class="chosen"><span>지원무기 ${state.support.length}/4</span>
        <button data-action="build" class="outline loadout">${state.support.map(id => img(weapon(id))).join('') || '선택 안 함'}<b>변경</b></button></div>
      <div class="chosen"><span>화력 기준</span>${select('density',[['multi','4표적 합산'],['single','단일 표적']],'화력 기준')}</div>
    </div>
    <div class="sliders">${slider('efficiency','화력 효율',5,100)}${slider('pickup','XP 회수율',0,100)}
      ${slider('health','적 체력',25,200)}${slider('amount','일반·엘리트 수',25,200)}</div>
  </div>`;
  $('panel').innerHTML = `<div class="controls time">
    ${select('difficulty',[['normal','일반'],['rise','심연 1~9'],['rise10','심연 10']],'난이도')}
    ${segments('seconds',[[30,'30초'],[60,'1분'],[300,'5분']],'집계 구간')}
    ${sim ? '' : slider('pickup','XP 회수율',0,100)}
    ${reset}<div class="grow"></div>
    ${segments('display',[['graph','그래프','graph'],['table','표','table']],'보기 방식')}
    ${download}
  </div>${sim ? settings + `<div class="notes">
    <span>일반 전투의 성장 속도와 장비를 조정했을 때 남긴 생존 시간과 증강 조합도 비교해 봐.</span>
    <a class="outline" href="battles.html?v=__BUILD__">이전 일반 전투 기록 보기 →</a>
  </div>` : ''}<div id="results"></div>`;
  refreshTime();
}
function stat(label, value, unit = '') {
  return `<div><span>${label}</span><strong>${value}</strong> ${unit && `<small>${unit}</small>`}</div>`;
}
function refreshTime() {
  const sim = tab === 'sim';
  build = sim ? [weapon(state.main), ...state.support.map(weapon)] : null;
  rows = groupRows(timeline(waves, simSettings(), build), state.seconds);
  const last = rows[rows.length - 1];
  const peak = rows.reduce((a,b) => a.perMinute > b.perMinute ? a : b);
  const worst = rows.reduce((a,b) => a.coverage < b.coverage ? a : b);
  const deficit = rows.filter(r => r.cleared + 1e-6 < r.count);
  const fewest = rows.reduce((a,b) => a.cleared/a.count < b.cleared/b.count ? a : b);
  const summary = sim
    ? stat('일부 미처치 구간', deficit.length, '/ ' + rows.length) + stat('평균 화력 충족률 최저', num(worst.coverage * 100,1), '%') +
      stat('최종 예상 레벨', 'Lv.' + last.level) + stat('예상 획득 XP', num(last.total))
    : stat('총 예상 경험치', num(last.total), 'XP') + stat('분당 평균', dps(last.total * 60 / last.end), 'XP') +
      stat('최종 예상 레벨', 'Lv.' + last.level) + stat('분당 XP 최고 구간', interval(peak));
  const title = sim ? '캐릭터 화력과 필요 DPS' : '시간대별 경험치';
  const graph = state.display === 'graph';
  const legend = sim ? `<div class="legend"><span style="--color:${palette[1]}">캐릭터 DPS</span><span style="--color:#ff897b">필요 DPS</span></div>` :
    segments('metric',[['xp','분당 XP'],['total','누적 XP'],['level','레벨']], '경험치 지표');
  if (state.index === null || !rows[state.index]) state.index = rows.indexOf(sim ? (deficit.length ? fewest : worst) : peak);
  $('results').innerHTML = `<section class="card analysis">
    <div class="stats">${summary}</div>
    <div class="title-row"><h2>${title}</h2>${graph ? legend : ''}</div>
    ${graph ? '<div id="plot" class="chart"></div>' : timeTable(sim)}
    <div id="readout"></div>
    <div class="caption">${icon('info')}<span>${sim ?
      '필요 DPS는 그 구간에 나온 적을 모두 잡는 데 필요한 초당 피해량이야. 적 체력과 물량을 100%로 놓으면 게임에 적용된 출현 일정과 체력을 기준으로 계산해.' :
      '등장한 적을 모두 처치할 때의 예상치야. 적 종류와 특수 진형을 ' + waves.samples + '회씩 뽑아 평균을 냈어.'}
      ${graph ? ' 그래프를 누르면 구간별 수치가 나와. ◆는 중간 보스가 등장한 구간이야.' : ''}</span></div>
  </section>
  ${sim ? finalBattle(last) : `<p class="notes">실제 획득량은 조준과 이동, 적 생존 수 제한, 상자 보상 등에 따라 달라져. <a href="#sim">장비 조합으로 시뮬레이션 →</a></p>`}`;
  resetCharts();
  if (graph) {
    const metric = state.metric;
    const name = {xp:'XP / 분', total:'누적 XP', level:'Lv.'}[metric];
    const series = sim ?
      [{label:'필요 DPS', values:rows.map(r => r.required), color:'#ff897b'},
       {label:'캐릭터 DPS', values:rows.map(r => r.dps), color:palette[1]}] :
      [{label:name, values:rows.map(r => metric === 'xp' ? r.perMinute : r[metric]), color:metric === 'level' ? palette[2] : palette[1], bar:metric === 'xp'}];
    plot($('plot'), {labels:rows.map(r => minute(r.end)), series, title, unit:sim ? 'DPS' : name, selected:state.index,
      markers: rows.flatMap((r,i) => r.boss ? [i] : []),
      tips:i => `<b>${interval(rows[i])} · Lv.${rows[i].level}</b>` +
        series.map(s => tipLine(s.label, num(s.values[i], !sim && metric === 'level' ? 0 : 1), s.color)).join('') +
        tipLine('구간 XP', dps(rows[i].xp)) + (rows[i].boss ? tipLine('◆', escape(rows[i].bossName),'#ff957b') : ''),
      onPick: i => { state.index = i; readout(); }});
  }
  readout();
}
function readout() {
  const r = rows[state.index], sim = tab === 'sim';
  const head = `<b>${interval(r)}</b>${r.boss ? `<span class="boss">◆ ${escape(r.bossName)} · ${r.boss > 1 ? '합계 ' : ''}${num(r.bossHp)} HP</span>` : ''}`;
  const extra = sim
    ? `<span>평균 화력 <b class="${r.coverage < 1 ? 'deficit' : 'positive'}">${num(100*r.coverage,1)}%</b></span>
       <span>예상 처치율 <b class="${r.cleared + 1e-6 < r.count ? 'deficit' : 'positive'}">${num(100*r.cleared/r.count,1)}%</b></span>
       <span>캐릭터 <b>${dps(r.dps)} DPS</b></span><span>필요 <b>${dps(r.required)} DPS</b></span>`
    : `<span>구간 <b>${dps(r.xp)} XP</b></span><span>분당 <b>${dps(r.perMinute)} XP</b></span><span>누적 <b>${dps(r.total)} XP</b></span>`;
  const ranks = sim ? allocate(r.level, build.length, state.priority) : [];
  $('readout').innerHTML = `<div class="readout">${head}${extra}<span>종료 <b>Lv.${r.level}</b></span><span>등장 <b>${dps(r.count)}마리</b></span></div>
    ${sim ? `<div class="tuning">
      <h3>이 구간의 평균 화력에 맞추려면</h3>
      <p>수량 유지 시 평균 체력 <strong>${dps(r.avgHp)} → ${dps(r.targetHp)} HP</strong>
      <span>또는</span> 체력 유지 시 일반·엘리트 <strong>${dps(r.count - r.boss)} → ${dps(r.targetCount)}마리</strong></p>
      <p class="muted">${r.dps * (r.end-r.start) < r.bossHp ? '중간 보스만 남겨도 화력이 부족해. ' : ''}현재 화력에서 한 항목만 바꾼 추정치야. 수량 조절 시 중간 보스는 유지해.</p>
      <div class="build-list">${build.map((w,i) => `<span>${img(w)}${escape(w.name)} ${ranks[i] ? 'Lv.' + (ranks[i] - 1) : '미획득'}</span>`).join('')}</div>
    </div>` : ''}`;
  document.querySelectorAll('tr[data-row]').forEach(tr => tr.classList.toggle('active', +tr.dataset.row === state.index));
}
function finalBattle(last) {
  const source = waves.modes.find(m => m.id === (state.difficulty === 'normal' ? 'normal' : 'ascended'));
  const single = power(build, last.level, state, 'single');
  const bosses = state.difficulty === 'rise10' ? [source.guardian,...source.finals] : source.finals;
  return `<section class="card final"><h2>${minute(last.end)} 최종전</h2><span>단일 화력 <b>${dps(single)} DPS</b></span>
    ${bosses.map(b => {
      const hp = b.hp * state.health / 100;
      return `<span>${escape(b.name)} · ${num(hp)} HP <b>약 ${dps(hp / single)}초</b></span>`;
    }).join('')}
    <p class="muted">최종전 시작 시점의 단일 표적 화력 기준이야. 이동과 무적 시간은 제외해.${bosses.length > 1 ? ' 심연 10에서는 수호자를 쓰러뜨리면 사도가 이어서 등장해.' : ''}</p></section>`;
}
const xpColumns = ['구간','등장 수','엘리트','보스','구간 XP','분당 XP','누적 XP','종료 Lv.'];
const simColumns = ['구간','등장 수','평균 HP','총 HP','구간 XP','종료 Lv.','캐릭터 DPS','필요 DPS','평균 충족률','예상 처치율','일반·엘리트 평균 HP','보스 합계 HP'];
function rowValues(r, sim) {
  return sim ? [interval(r), dps(r.count), dps(r.avgHp), num(r.hp), dps(r.xp), r.level, dps(r.dps), dps(r.required), num(r.coverage*100,1)+'%',num(r.cleared/r.count*100,1)+'%',
    dps((r.hp - r.bossHp) / (r.count - r.boss)), num(r.bossHp)] :
    [interval(r),dps(r.count),r.elite,r.bossName || '–',dps(r.xp),dps(r.perMinute),dps(r.total),r.level];
}
function timeTable(sim) {
  return `<div class="scroll" tabindex="0" role="region" aria-label="시간 구간별 평균"><table class="time-table">
    <thead><tr>${(sim ? simColumns : xpColumns).map(v => `<th scope="col">${v}</th>`).join('')}</tr></thead>
    <tbody>${rows.map((r,i) => `<tr data-row="${i}">${rowValues(r,sim).map((v,c) => c === 0 ?
      `<th scope="row"><button data-action="row" data-row="${i}">${v}</button></th>` :
      `<td class="${sim && (c === 8 || c === 9) ? ((c === 8 ? r.coverage < 1 : r.cleared + 1e-6 < r.count) ? 'deficit' : 'positive') : ''}">${escape(v)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
}

function modal(title, content) {
  const dialog = $('detail');
  dialog.innerHTML = `<div class="title-row"><h2 id="dialog-title">${title}</h2>
    <button class="link" data-action="close" aria-label="닫기">${icon('close')}</button></div>${content}`;
  if (!dialog.open) dialog.showModal();
  dialog.scrollTop = 0;
}
function inspect(w) {
  const series = ['single','multi'].map((t,i) => ({label:targetName(t),color:palette[i],values:w[t]}));
  modal(img(w) + escape(w.name),
    `<div class="legend"><span style="--color:${palette[0]}">단일 표적</span><span style="--color:${palette[1]}">4표적 합산</span></div>
    <div id="weaponPlot" class="chart"></div>
    <table class="detail-table"><thead><tr><th>Lv.</th><th>강화 카드</th><th>단일 DPS</th><th>4표적 DPS</th></tr></thead>
    <tbody><tr><th>0</th><td>장비 획득</td><td>${dps(w.base.single)}</td><td>${dps(w.base.multi)}</td></tr>${w.picks.map((name,i) => `<tr><th class="t${Math.floor(i/4)}">${i+1}</th><td>${escape(name)}</td><td>${dps(w.single[i])}</td><td>${dps(w.multi[i])}</td></tr>`).join('')}</tbody></table>
    <p class="muted">${kindName(w.kind)} 기준 빌드 · 단계마다 위에서부터 카드 한 장씩 추가해 측정했어. 각 특성의 발동 조건과 표적 배치에 따라 DPS가 낮아질 수도 있어.</p>`);
  levelChart($('weaponPlot'),series);
  $('detail').append($('tooltip'));
}
function help() {
  modal('계산 기준', `<div class="guide">
    <h3>일반 전투의 장비 레벨과 DPS</h3>
    <p>첫 카드는 장비만 획득해. 이후 사용한 강화 카드 수가 장비 레벨이야. 등급마다 특성 1장과 능력치 3장을 더해 실버 1~4, 골드 5~8, 프리즘 9~12단계가 돼. 게임에선 등급마다 장비별 전체 후보에서 능력치를 다시 뽑고 이전 보너스는 유지해.</p>
    <p>화력을 비교할 수 있게 사격장에선 각 등급마다 별도 해금이 필요 없는 첫 특성과 정해진 순서의 능력치 카드를 사용했어. 장비 이름을 누르면 측정에 쓴 카드 순서가 보여.</p>
    <p>Godot 사격장에서 초당 ${arsenal.fps}프레임으로 ${arsenal.seconds}초간 계속 사격한 피해를 시간으로 나눈 값이야. 재장전과 발동 대기 시간을 포함해. 85px 앞의 고정 표적 1개 또는 밀집한 4개가 받은 피해를 합산해. 체력 조건은 표적 HP를 100%에서 0%까지 순환시켜 반영했어.</p>
    <p>지원무기는 무강화 권총으로 사격하면서 해당 장비에 기록된 피해만 집계해. 실전에서 폭발탄약 보급과 EMP충격파는 저격총 1발을 4발, 샷건·유탄발사기·바주카 1발을 2발로 계산해. 최소 발동 간격은 각각 0.65초와 0.60초야. <a href="battles.html?v=__BUILD__#gear">이전 일반 전투 기록</a>에서 패치 당시의 장비별 딜 지분을 확인할 수 있어.</p>
    <h3>경험치와 등장 수</h3>
    <p>일반·심연 전투는 ${waves.seconds}초마다 기본 물량과 체력이 바뀌어. 1분부터 1분 간격으로 중간 보스가 ${waves.midBossCount}번 나오고, ${duration()/60}분에 최종전이 시작돼. 중간 보스를 못 잡으면 다음 보스와 동시에 상대하게 돼. 캐릭터 레벨이 낮아도 적이 약해지지 않아.</p>
    <p>일반 전투 ${duration()/60}분의 출현 시각을 따라 적 종류와 특수 진형을 ${waves.samples}회씩 추출한 평균이야. 일반 전장 공통 규칙에 기본 출현 배율 ×${waves.spawnMul}과 경험치 배율 ×${waves.xpMul}을 적용해. 심연은 특수 웨이브마다 엘리트가 한 마리 추가되고 심연 10은 최종전이 연전이야.</p>
    <p>경험치 탭은 등장한 적을 전부 처치한다고 가정해. ${waves.seconds}초 동안 균등하게 처치하고 즉시 회수하며 레벨이 오르는 순간부터 새 드롭량을 적용해. 엘리트 추가 XP는 평균값을 사용해. 회수율은 드롭한 XP 중 획득한 비율이야.</p>
    <p>상자·신전·구조물과 보스 소환수, 생존 수 제한으로 생기는 출현 지연, 중간 보스 처치 지연은 제외해. 실제 이용자의 플레이 통계와는 차이가 있어.</p>
    <h3>전투 시뮬레이션</h3>
    <p>레벨당 카드 1장을 주무기부터 순환 배분해. 주무기 우선은 주무기에 획득 1장과 강화 12장을 쓴 뒤 지원무기에 순환 배분해. 무기 교체, 상자, 축복, 무작위 선택지와 장비 간 시너지는 제외해.</p>
    <p>캐릭터 DPS는 선택한 장비의 측정값 합계에 화력 효율을 곱한 값이야. 빗나감과 초과 피해 등을 반영할 수 있게 기본 효율을 예시로 ${defaults.efficiency}%로 뒀어. 물량 조절은 일반 적과 엘리트의 출현 기댓값에 곱하고 체력 조절은 보스까지 적용해.</p>
    <p>필요 DPS는 출현한 적의 총 체력을 구간 초로 나눈 값이야. 충족률은 캐릭터 DPS를 필요 DPS로 나눈 비율이야. ${waves.seconds}초마다 처리 가능한 체력 비율만큼 경험치를 얻고, 남은 적과 초과 화력은 다음 구간으로 넘기지 않아. 100%는 구간 내 전멸 기준이야. 회피나 생존, 지나가는 적에 따라 실제 클리어 여부가 달라져.</p>
  </div>`);
}
function editBuild() {
  const focus = document.activeElement?.dataset.id;
  modal('지원무기 선택', `<p class="muted">선택한 순서대로 강화해. ${state.support.length}/4개 선택</p>
    <div class="support-list">${supports.map(w => toggleWeapon(w,state.support,4,'support')).join('')}</div>
    <button class="done" data-action="close">완료</button>`);
  if (focus) $('detail').querySelector('[data-id="' + focus + '"]')?.focus();
}
function exportCsv() {
  const sim = tab === 'sim';
  const lines = [];
  if (tab === 'weapons') {
    lines.push(['분류','장비','장비 Lv.','강화 카드','단일 DPS','4표적 합산 DPS','측정 시간(초)']);
    for (const w of sorted()) {
      lines.push([kindName(w.kind),w.name,0,"장비 획득",w.base.single,w.base.multi,arsenal.seconds]);
      for (const i of range) lines.push([kindName(w.kind),w.name,i,w.picks[i-1],w.single[i-1],w.multi[i-1],arsenal.seconds]);
    }
    const w = arsenal.starter;
    if (state.kind !== 'support') lines.push(['시작 전용',w.name,'','',w.single[0],w.multi[0],arsenal.seconds]);
  } else {
    const difficulty = {normal:'일반',rise:'심연 1~9',rise10:'심연 10'}[state.difficulty];
    lines.push([...(sim ? simColumns : xpColumns),'난이도','회수율(%)', ...(sim ?
      ['보스','누적 XP','목표 평균 HP','목표 일반·엘리트 수','화력 효율(%)','체력(%)','물량(%)','표적','장비별 강화','강화 순서'] : [])]);
    for (const r of rows) {
      const ranks = sim ? allocate(r.level,build.length,state.priority) : [];
      const values = rowValues(r,sim).map(value => String(value).replaceAll(',',''));
      lines.push([...values,difficulty,state.pickup, ...(sim ? [r.bossName,+r.total.toFixed(2),+r.targetHp.toFixed(2),
        +r.targetCount.toFixed(2),state.efficiency,state.health,state.amount,targetName(state.density),
        build.map((w,i) => w.name+' Lv.' + ranks[i]).join(' / '),state.priority === 'even' ? '균등' : '주무기 우선'] : [])]);
    }
  }
  const csv = lines.map(row => row.map(v => '"' + String(v).replaceAll('"','""') + '"').join(',')).join('\r\n');
  const link = document.createElement('a');
  link.href = URL.createObjectURL(new Blob(['\ufeff',csv], {type:'text/csv;charset=utf-8;'}));
  link.download = 'survivor-arena-' + tab + '.csv';
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 1000);
}

function render() {
  if (tab === 'weapons') renderWeapons();
  else renderTime();
}
function change(key, value, element) {
  if (key === 'kind') state.compare = [];
  if (['seconds','difficulty'].includes(key)) state.index = null;
  state[key] = typeof state[key] === 'number' ? Number(value) : value;
  const match = element.matches('select') ? 'select[data-key="'+key+'"]' : '[data-key="'+key+'"][data-value="'+value+'"]';
  render();
  $('panel').querySelector(match)?.focus({preventScroll:true});
}
document.addEventListener('click', e => {
  const button = e.target.closest('button');
  if (e.target === $('detail')) {
    const box = e.target.getBoundingClientRect();
    if (e.clientX < box.left || e.clientX > box.right || e.clientY < box.top || e.clientY > box.bottom) $('detail').close();
  }
  if (!button) {
    const row = e.target.closest('tr[data-id], tr[data-row]');
    if (row) row.querySelector('button').click();
    return;
  }
  const {action, id, key, value, level, row} = button.dataset;
  if (key) return change(key,value,button);
  if (!tab && action !== 'close') return;
  if (['help','close','csv'].includes(action)) {
    if (action === 'help') help();
    if (action === 'close') $('detail').close();
    if (action === 'csv') exportCsv();
    return;
  }
  if (action === 'jump') {
    const box = document.querySelector('.scroll');
    box.scrollLeft = +button.dataset.tier * box.querySelector('.tier').offsetWidth;
    return;
  }
  if (action === 'inspect') return inspect(weapon(id));
  if (action === 'build') return editBuild();
  if (action === 'row') {
    state.index = +row;
    readout();
    $('readout').scrollIntoView({block:'nearest'});
    return;
  }
  if (action === 'compare' || action === 'support') {
    const ids = state[action];
    state[action] = ids.includes(id) ? ids.filter(v => v !== id) : [...ids, id];
    if (action === 'support') return editBuild();
  }
  if (action === 'sort') {
    state.order = state.level === +level ? -state.order : -1;
    state.level = +level;
  }
  if (action === 'reset') {
    for (const k of ['main','support','seconds','difficulty','pickup','priority','density','efficiency','health','amount','index']) state[k] = defaults[k];
    if (tab === 'sim') state.pickup = reference.pickup;
  }
  const scroll = document.querySelector('.scroll');
  const pos = scroll ? [scroll.scrollLeft,scroll.scrollTop] : null;
  const picker = document.querySelector('.picker')?.scrollTop;
  render();
  if (pos) document.querySelector('.scroll')?.scrollTo(...pos);
  if (picker) document.querySelector('.picker')?.scrollTo(0,picker);
  const attr = id ? '[data-id="'+id+'"]' : level ? '[data-level="'+level+'"]' : '';
  $('panel').querySelector('[data-action="'+action+'"]'+attr)?.focus({preventScroll:true});
});
$('panel').addEventListener('change', e => {
  if (e.target.matches('select')) change(e.target.dataset.key,e.target.value,e.target);
});
$('panel').addEventListener('input', e => {
  if (!e.target.matches('input[type=range]')) return;
  const key = e.target.dataset.key;
  state[key] = +e.target.value;
  $(key).value = state[key] + '%';
  refreshTime();
});
$('detail').addEventListener('close', () => {
  document.body.append($('tooltip'));
  if (tab === 'sim' && $('detail').querySelector('.support-list')) {
    renderTime();
    $('panel').querySelector('[data-action="build"]').focus({preventScroll:true});
  }
  $('detail').replaceChildren();
  resetCharts();
});
window.addEventListener('scroll',hideTip,true);
document.addEventListener('pointerdown',hideTip);
function go() {
  const hash = location.hash.slice(1);
  if (tab === 'xp' || tab === 'sim') pickupByTab[tab] = state.pickup;
  tab = ['xp','sim'].includes(hash) ? hash : 'weapons';
  if (tab !== 'weapons') state.pickup = pickupByTab[tab];
  state.index = null;
  if ($('detail').open) $('detail').close();
  document.querySelectorAll('#tabs a').forEach(a => {
    if (a.hash === '#' + tab) a.setAttribute('aria-current','page');
    else a.removeAttribute('aria-current');
  });
  render();
}
async function load(name) {
  const response = await fetch('./' + name + '.json?v=__BUILD__');
  if (!response.ok) throw new Error(name + ' ' + response.status);
  return response.json();
}
const duration = () => waves.duration;
async function start() {
  [arsenal, waves] = await Promise.all([load('weapons'),load('waves')]);
  main = arsenal.weapons.filter(w => w.kind === 'main');
  supports = arsenal.weapons.filter(w => w.kind === 'support');
  $('summary').innerHTML = `<span>${icon('gun')}주무기 ${main.length}종</span><span>${icon('layers')}지원무기 ${supports.length}종</span><span>${icon('clock')}일반 전투 ${duration()/60}분</span>`;
  window.addEventListener('hashchange',go);
  go();
  $('panel').removeAttribute('aria-busy');
}
start().catch(error => {
  console.error(error);
  $('panel').innerHTML = '<p class="empty" role="alert">데이터를 불러오지 못했어. <a href="">다시 시도</a></p>';
});
