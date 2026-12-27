// The same axes and accessible cursor serve all three views.
export const palette = ['#ffbd66', '#67dbce', '#b59bff', '#ff839f', '#81bdff', '#e6e57e'];
const tooltip = () => document.getElementById('tooltip');
export function hideTip() {
  tooltip().hidden = true;
}
export function showTip(html, x, y) {
  const tip = tooltip();
  tip.innerHTML = html;
  tip.hidden = false;
  tip.style.left = Math.max(6, Math.min(innerWidth - tip.offsetWidth - 6, x + 14)) + 'px';
  tip.style.top = Math.max(6, Math.min(innerHeight - tip.offsetHeight - 6, y - tip.offsetHeight - 14)) + 'px';
}

const charts = new Map();
const observer = new ResizeObserver(entries => {
  for (const entry of entries) charts.get(entry.target)?.();
});

export function resetCharts() {
  for (const element of charts.keys()) {
    if (!element.isConnected) {
      observer.unobserve(element);
      charts.delete(element);
    }
  }
  hideTip();
}

function tickStep(max) {
  const scale = Math.pow(10, Math.floor(Math.log10(max / 5)));
  return [1, 2, 2.5, 5, 10].find(n => n * scale >= max / 5) * scale;
}

export function plot(el, {labels, series, title, tips, markers = [], selected, onPick, unit}) {
  if (!el || !series.length) return;
  el.tabIndex = 0;
  el.setAttribute('role', 'group');
  el.setAttribute('aria-label', title + '. 좌우 방향키로 값 확인');
  let cursor = selected ?? labels.length - 1;
  const draw = () => {
    const w = el.clientWidth, h = el.clientHeight;
    if (!w || !h) return;
    const left = w < 500 ? 39 : 53, right = w - 22;
    const top = 27, bottom = h - 34, width = right - left;
    const n = labels.length;
    const max = Math.max(1, ...series.flatMap(s => s.values));
    const tick = tickStep(max), limit = Math.ceil(max / tick) * tick;
    const bar = series.some(s => s.bar);
    const step = width / (bar ? n : n - 1);
    const x = i => left + step * (bar ? i + .5 : i);
    const y = v => bottom - (bottom - top) * v / limit;
    const line = (x1, y1, x2, y2, extra = '') =>
      `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" ${extra}/>`;
    let svg = `<svg viewBox="0 0 ${w} ${h}" aria-hidden="true"><text x="${left}" y="12">${unit}</text>`;
    for (let v = 0; v <= limit; v += tick) {
      const text = v >= 10000 ? (v / 1000) + 'k' : String(v);
      svg += line(left, y(v), right, y(v), 'class="grid"');
      svg += `<text x="${left - 9}" y="${y(v) + 4}" text-anchor="end">${text}</text>`;
    }
    const skip = Math.max(1, Math.ceil((n - 1) / Math.floor(width / (n === 12 ? 40 : 62))));
    labels.forEach((label, i) => {
      if (i !== n - 1 && (i % skip !== 0 || n - 1 - i < skip * .7)) return;
      svg += `<text x="${x(i)}" y="${bottom + 22}" text-anchor="middle">${label}</text>`;
    });
    for (const i of markers) {
      svg += line(x(i), top, x(i), bottom, 'stroke="#ff957b" opacity=".35" stroke-dasharray="4 4"');
      svg += `<path fill="#ff957b" d="M${x(i)} 17l4 4-4 4-4-4z"/>`;
    }
    for (const s of series) {
      if (s.bar) {
        const bw = Math.min(74, step * .68);
        svg += s.values.map((v, i) =>
          `<rect fill="${s.color}" x="${x(i) - bw / 2}" y="${y(v)}" width="${bw}" height="${bottom - y(v)}" rx="2" opacity=".87"/>`
        ).join('');
      } else {
        const points = s.values.map((v, i) => x(i) + ',' + y(v)).join(' ');
        if (series.length === 1) {
          svg += `<polygon points="${x(0)},${bottom} ${points} ${x(n - 1)},${bottom}" fill="${s.color}" opacity=".09"/>`;
        }
        svg += `<polyline points="${points}" stroke="${s.color}" stroke-width="2.6" fill="none" stroke-linejoin="round"/>`;
        if (n <= 16) svg += s.values.map((v, i) =>
          `<circle cx="${x(i)}" cy="${y(v)}" r="3" fill="${s.color}"/>`).join('');
      }
    }
    el.innerHTML = svg + '<g class="cursor"></g></svg><span class="sr" aria-live="polite"></span>';
    const group = el.querySelector('.cursor');
    function focus(i, show = true) {
      cursor = Math.min(n - 1, Math.max(0, i));
      const px = x(cursor);
      group.innerHTML = line(px, top, px, bottom, 'stroke="#d7defb" opacity=".6" stroke-dasharray="3 3"') +
        series.map(s => `<circle cx="${px}" cy="${y(s.values[cursor])}" r="4.5" fill="${s.color}" stroke="#14131c" stroke-width="2"/>`).join('');
      if (show) {
        const bounds = el.getBoundingClientRect();
        showTip(tips(cursor), bounds.left + px, bounds.top + h * .58);
        el.querySelector('.sr').textContent = tooltip().innerText;
      }
    }
    const index = e => Math.round((e.clientX - el.getBoundingClientRect().left - x(0)) / step);
    const clear = () => {
      hideTip();
      if (selected === undefined) group.innerHTML = '';
      else focus(selected, false);
    };
    el.onpointermove = e => { if (e.pointerType !== 'touch') focus(index(e)); };
    el.onclick = e => {
      focus(index(e));
      selected = cursor;
      onPick?.(selected);
    };
    el.onpointerleave = clear;
    el.onblur = clear;
    el.onkeydown = e => {
      if (e.key === 'Escape') clear();
      if (!['ArrowRight', 'ArrowLeft', 'Home', 'End'].includes(e.key)) return;
      e.preventDefault();
      focus(e.key === 'Home' ? 0 : e.key === 'End' ? n - 1 : cursor + (e.key === 'ArrowRight' ? 1 : -1));
      if (onPick) { selected = cursor; onPick(cursor); }
    };
    clear();
  };
  charts.set(el, draw);
  observer.observe(el);
  draw();
}
