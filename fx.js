/* ZASMS visual effects: particle network, cursor glow, card tilt, clock, alert ticker */
'use strict';
(function () {
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const WASTE = document.documentElement.classList.contains('theme-waste');
  document.getElementById('themeBtn')?.addEventListener('click', () => {
    localStorage.setItem('zasmsTheme', WASTE ? 'neon' : 'waste'); location.reload(); });

  /* particle network on <canvas id="fx"> */
  const cv = document.getElementById('fx');
  if (cv && !reduce) {
    const ctx = cv.getContext('2d'); let W, H, pts = []; const mouse = {x: -999, y: -999};
    const COLORS = WASTE ? ['242,183,5', '200,80,30', '155,209,42', '163,154,133'] : ['0,229,255', '255,43,214', '182,255,59', '138,92,255'];
    const resize = () => {
      W = cv.width = innerWidth; H = cv.height = innerHeight;
      pts = Array.from({length: Math.min(90, Math.floor(W * H / 20000))}, () => ({
        x: Math.random() * W, y: Math.random() * H, vx: (Math.random() - .5) * .45, vy: (Math.random() - .5) * .45,
        r: Math.random() * 1.8 + .6, c: COLORS[Math.floor(Math.random() * COLORS.length)]}));
    };
    addEventListener('resize', resize); resize();
    addEventListener('mousemove', (e) => { mouse.x = e.clientX; mouse.y = e.clientY; });
    (function loop() {
      ctx.clearRect(0, 0, W, H);
      for (const p of pts) {
        p.x += p.vx; p.y += p.vy;
        if (p.x < 0 || p.x > W) p.vx *= -1; if (p.y < 0 || p.y > H) p.vy *= -1;
        const dx = p.x - mouse.x, dy = p.y - mouse.y, d = Math.hypot(dx, dy);
        if (d < 120) { p.x += dx / d * 1.6; p.y += dy / d * 1.6; }
        ctx.beginPath(); ctx.arc(p.x, p.y, p.r, 0, 6.283); ctx.fillStyle = `rgba(${p.c},.9)`; ctx.shadowBlur = 10; ctx.shadowColor = `rgb(${p.c})`; ctx.fill();
      }
      ctx.shadowBlur = 0;
      for (let i = 0; i < pts.length; i++) for (let j = i + 1; j < pts.length; j++) {
        const d = Math.hypot(pts[i].x - pts[j].x, pts[i].y - pts[j].y);
        if (d < 130) { ctx.strokeStyle = `rgba(${pts[i].c},${(1 - d / 130) * .28})`; ctx.lineWidth = .7;
          ctx.beginPath(); ctx.moveTo(pts[i].x, pts[i].y); ctx.lineTo(pts[j].x, pts[j].y); ctx.stroke(); }
      }
      requestAnimationFrame(loop);
    })();
  }

  /* cursor glow */
  const glow = document.getElementById('glow');
  if (glow && !reduce) addEventListener('mousemove', (e) => { glow.style.left = e.clientX + 'px'; glow.style.top = e.clientY + 'px'; });

  /* 3D tilt for .tilt elements */
  if (!reduce) document.addEventListener('mousemove', (e) => {
    const el = e.target.closest?.('.tilt'); if (!el) return;
    const r = el.getBoundingClientRect(), x = (e.clientX - r.left) / r.width - .5, y = (e.clientY - r.top) / r.height - .5;
    el.style.transform = `perspective(900px) rotateY(${x * 7}deg) rotateX(${-y * 7}deg) translateY(-4px)`;
  });
  document.addEventListener('mouseout', (e) => { const el = e.target.closest?.('.tilt'); if (el && !el.contains(e.relatedTarget)) el.style.transform = ''; });

  /* HUD clock */
  const clock = document.getElementById('clock');
  if (clock) { const t = () => { const d = new Date(); clock.textContent = d.toISOString().slice(0, 10) + '  ' + d.toTimeString().slice(0, 8); }; t(); setInterval(t, 1000); }

  /* alert ticker */
  window.addEventListener('DOMContentLoaded', async () => {
    const tr = document.getElementById('trackTicker'); if (!tr || typeof loadAlerts !== 'function') return;
    const d = await loadAlerts();
    const items = d.alerts.slice(0, 12).map((a) => `<span class="${a.level === 'critical' ? 'c' : ''}"><b>[${a.level.toUpperCase()}]</b>${esc(a.title)} - ${esc(a.detail)}</span>`);
    tr.innerHTML = items.length ? items.join('') : '<span><b>[OK]</b>All systems nominal. No active threats.</span>';
  });
})();
