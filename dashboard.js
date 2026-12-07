/* Dashboard: threat gauge, radar, shelter rings, neon Chart.js charts */
'use strict';
const WASTE = document.documentElement.classList.contains('theme-waste');
const N = WASTE ? {cyan: '#f2b705', magenta: '#c8501e', lime: '#9bd12a', violet: '#8c7a5b', amber: '#e8a317', red: '#e5383b', blue: '#6b8f71', text: '#cfc6b0', grid: 'rgba(232,223,204,.1)'}
  : {cyan: '#00e5ff', magenta: '#ff2bd6', lime: '#b6ff3b', violet: '#8a5cff', amber: '#ffb020', red: '#ff3355', blue: '#3d8bff', text: '#aab3e6', grid: 'rgba(120,140,255,.1)'};
Chart.defaults.color = N.text; Chart.defaults.font.family = "'Inter', sans-serif";
Chart.defaults.plugins.legend.labels.boxWidth = 10; Chart.defaults.plugins.legend.labels.usePointStyle = true;
Chart.defaults.animation.duration = 1400; Chart.defaults.animation.easing = 'easeOutQuart';
const STATUS = {Completed: N.lime, 'In Progress': N.cyan, Planned: N.violet, Failed: N.red, Aborted: N.amber,
  Healthy: N.lime, Injured: N.amber, Infected: N.red, Critical: N.magenta, Recovering: N.cyan};
const CAT = {Food: N.amber, Water: N.cyan, Medicine: N.magenta, Weapons: N.red, Fuel: WASTE ? '#b5651d' : '#ff7a2b', Equipment: N.violet};
const ring = (pct, color, r = 38) => { const c = 2 * Math.PI * r;
  return `<svg viewBox="0 0 90 90"><circle cx="45" cy="45" r="${r}" fill="none" stroke="rgba(255,255,255,.08)" stroke-width="7"/>
    <circle cx="45" cy="45" r="${r}" fill="none" stroke="${color}" stroke-width="7" stroke-linecap="round" stroke-dasharray="${c}" stroke-dashoffset="${c}"
      data-to="${c * (1 - Math.min(pct, 100) / 100)}" style="transition:stroke-dashoffset 1.5s cubic-bezier(.2,.8,.2,1);filter:drop-shadow(0 0 5px ${color})"/></svg>`; };
const vgrad = (ctx, a, b) => { const g = ctx.createLinearGradient(0, 0, 0, 280); g.addColorStop(0, a); g.addColorStop(1, b); return g; };
const scales = {x: {grid: {color: N.grid}, border: {display: false}}, y: {grid: {color: N.grid}, border: {display: false}, beginAtZero: true}};

(async function () {
  const d = await api('/api/dashboard'), s = d.stats, c = d.charts;
  document.querySelectorAll('[data-stat]').forEach((el) => countUp(el, s[el.dataset.stat] ?? 0));

  /* ---- threat gauge (heuristic computed from live data) ---- */
  const score = Math.min(100, s.critical_alerts * 3 + s.infected_survivors * 4 + s.ongoing_missions * 2);
  const idx = Math.max(5, 100 - score);
  const levels = [[15, 'CALM', N.lime, 'Situation stable. Stock and health are healthy.'], [35, 'GUARDED', N.cyan, 'Minor risks detected. Keep monitoring.'],
    [60, 'ELEVATED', N.amber, 'Infections and low stock require attention.'], [85, 'SEVERE', '#ff7a2b', 'Multiple critical alerts. Prioritise medical and supply runs.'],
    [101, 'CRITICAL', N.red, 'Outbreak conditions. Immediate command action needed.']];
  const L = levels.find((l) => score < l[0]);
  const g = document.getElementById('gVal'); g.style.color = L[2];
  requestAnimationFrame(() => setTimeout(() => { g.style.strokeDashoffset = 565.5 * (1 - idx / 100); }, 150));
  countUp(document.getElementById('gNum'), idx, 1400);
  const lv = document.getElementById('lvl'); lv.textContent = L[1]; lv.style.color = L[2]; lv.style.textShadow = `0 0 24px ${L[2]}`;
  document.getElementById('lvlTxt').textContent = L[3] + ' (index = 100 - alert/infection/mission score)';

  /* ---- radar blips + shelter rings ---- */
  const radar = document.getElementById('radar'), rings = document.getElementById('shelterRings');
  const palette = [N.cyan, N.lime, N.magenta, N.amber, N.violet, N.blue, '#ff7a2b', N.red];
  c.population.forEach((p, i) => {
    const pct = Math.round(p.current_population * 100 / p.capacity), a = i * 2.4 + .6, rad = 28 + ((i * 37) % 62);
    const b = document.createElement('i'); b.className = 'blip' + (pct >= 90 ? ' r' : '');
    b.style.left = `calc(50% + ${Math.cos(a) * rad}px - 4px)`; b.style.top = `calc(50% + ${Math.sin(a) * rad}px - 4px)`; b.style.animationDelay = `${i * .3}s`;
    b.title = p.shelter_name; radar.appendChild(b);
    const col = pct >= 90 ? N.red : palette[i % palette.length];
    rings.insertAdjacentHTML('beforeend', `<div class="sring tilt" style="--c:${col}"><div class="t">${ring(pct, col)}<b>${pct}%</b></div>
      <div class="nm">${esc(p.shelter_name)}</div><small>${p.current_population}/${p.capacity} survivors</small></div>`);
  });
  setTimeout(() => rings.querySelectorAll('circle[data-to]').forEach((e) => { e.style.strokeDashoffset = e.dataset.to; }), 300);

  /* ---- charts ---- */
  const popCtx = document.getElementById('cPop').getContext('2d');
  new Chart(popCtx, {type: 'bar', data: {labels: c.population.map((r) => r.shelter_name.split(' ')[0]), datasets: [
    {label: 'Population', data: c.population.map((r) => r.current_population), backgroundColor: vgrad(popCtx, N.cyan, N.violet), borderRadius: 8},
    {label: 'Capacity', data: c.population.map((r) => r.capacity), backgroundColor: vgrad(popCtx, N.magenta + 'aa', N.magenta + '22'), borderRadius: 8}]},
    options: {maintainAspectRatio: false, scales}});

  new Chart(document.getElementById('cMission'), {type: 'doughnut', data: {labels: c.missions.map((r) => r.status),
    datasets: [{data: c.missions.map((r) => r.n), backgroundColor: c.missions.map((r) => STATUS[r.status] || N.blue), borderColor: '#0a0d1f', borderWidth: 4, hoverOffset: 14}]},
    options: {maintainAspectRatio: false, cutout: '68%', plugins: {legend: {position: 'bottom'}}}});

  new Chart(document.getElementById('cRes'), {type: 'polarArea', data: {labels: c.resources.map((r) => r.category),
    datasets: [{data: c.resources.map((r) => r.total), backgroundColor: c.resources.map((r) => (CAT[r.category] || N.blue) + 'bb'), borderColor: '#0a0d1f'}]},
    options: {maintainAspectRatio: false, scales: {r: {grid: {color: N.grid}, ticks: {display: false}}}, plugins: {legend: {position: 'bottom'}}}});

  const months = [...new Set(c.consumption.map((r) => r.period))], cats = [...new Set(c.consumption.map((r) => r.resource_category))];
  const cc = document.getElementById('cCons').getContext('2d');
  new Chart(cc, {type: 'line', data: {labels: months, datasets: cats.map((cat) => {
    const col = CAT[cat] || N.blue, grd = cc.createLinearGradient(0, 0, 0, 280); grd.addColorStop(0, col + '66'); grd.addColorStop(1, col + '00');
    return {label: cat, borderColor: col, backgroundColor: grd, fill: true, tension: .4, borderWidth: 2.5, pointRadius: 4, pointBackgroundColor: col,
      data: months.map((m) => c.consumption.find((r) => r.period === m && r.resource_category === cat)?.total_consumed || 0)}; })},
    options: {maintainAspectRatio: false, interaction: {mode: 'index', intersect: false}, scales}});

  new Chart(document.getElementById('cHealth'), {type: 'doughnut', data: {labels: c.health.map((r) => r.status),
    datasets: [{data: c.health.map((r) => r.n), backgroundColor: c.health.map((r) => STATUS[r.status] || N.blue), borderColor: '#0a0d1f', borderWidth: 4, hoverOffset: 14}]},
    options: {maintainAspectRatio: false, cutout: '55%', plugins: {legend: {position: 'bottom'}}}});

  const a = await loadAlerts();
  document.getElementById('threatFeed').innerHTML = a.alerts.length ? a.alerts.slice(0, 16).map(alertItemHtml).join('') : '<div class="empty">No active threats.</div>';
})().catch((e) => toast(e.message, 'error'));
