/* ZASMS shared front-end toolkit */
'use strict';

const CSRF = document.querySelector('meta[name="csrf-token"]')?.content || '';

/* ---------- helpers ---------- */
const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) =>
  ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'}[c]));
const todayStr = () => new Date().toISOString().slice(0, 10);

async function api(url, {method = 'GET', body} = {}) {
  const opts = {method, headers: {'X-CSRF-Token': CSRF}};
  if (body !== undefined) {
    opts.headers['Content-Type'] = 'application/json';
    opts.body = JSON.stringify(body);
  }
  const res = await fetch(url, opts);
  if (res.status === 401) { location.href = '/login'; throw new Error('Session expired'); }
  let data = {};
  try { data = await res.json(); } catch (e) { /* non-JSON */ }
  if (!res.ok) throw new Error(data.error || `Request failed (${res.status})`);
  return data;
}

/* ---------- toasts ---------- */
function toast(msg, type = 'success') {
  const box = document.getElementById('toasts');
  const icon = {success: 'fa-circle-check', error: 'fa-circle-xmark', warn: 'fa-triangle-exclamation'}[type];
  const el = document.createElement('div');
  el.className = `toast ${type}`;
  el.innerHTML = `<i class="fa-solid ${icon}"></i><div>${esc(msg)}</div>`;
  box.appendChild(el);
  setTimeout(() => { el.style.opacity = 0; el.style.transition = '.4s'; setTimeout(() => el.remove(), 400); }, 4800);
}

/* ---------- modal ---------- */
function openModal(title, html, {wide = false, footer = ''} = {}) {
  closeModal();
  const o = document.createElement('div');
  o.className = 'overlay'; o.id = 'modalOverlay';
  o.innerHTML = `<div class="modal ${wide ? 'wide' : ''}" role="dialog" aria-modal="true">
      <header><h3>${esc(title)}</h3><button class="x" aria-label="Close"><i class="fa-solid fa-xmark"></i></button></header>
      <div class="body">${html}</div>${footer ? `<footer>${footer}</footer>` : ''}</div>`;
  o.addEventListener('mousedown', (e) => { if (e.target === o) closeModal(); });
  o.querySelector('.x').onclick = closeModal;
  document.body.appendChild(o);
  return o;
}
function closeModal() { document.getElementById('modalOverlay')?.remove(); }
document.addEventListener('keydown', (e) => { if (e.key === 'Escape') closeModal(); });

function confirmDialog(message, confirmLabel = 'Confirm') {
  return new Promise((resolve) => {
    const o = openModal('Confirm action', `<p>${esc(message)}</p>`, {
      footer: `<button class="btn" data-no>Cancel</button><button class="btn danger" data-yes>${esc(confirmLabel)}</button>`});
    o.querySelector('[data-no]').onclick = () => { closeModal(); resolve(false); };
    o.querySelector('[data-yes]').onclick = () => { closeModal(); resolve(true); };
    o.querySelector('.x').onclick = () => { closeModal(); resolve(false); };
  });
}

/* ---------- badges ---------- */
const BADGE = {
  green: ['Healthy', 'Active', 'Completed', 'Recovered', 'OK', 'Stable', 'None', 'AVAILABLE', 'Low'],
  red: ['Critical', 'Infected', 'Failed', 'CRITICAL', 'Compromised', 'OVERCROWDED', 'Abandoned', 'High', 'Quarantined'],
  amber: ['Injured', 'LOW', 'Full', 'NEAR CAPACITY', 'Under Treatment', 'Moderate', 'Recovering', 'Aborted', 'Assigned', 'Medium'],
  blue: ['In Progress', 'Planned', 'Collection', 'Transfer In'],
};
function badge(v) {
  if (v === null || v === undefined || v === '') return '<span class="badge b-grey">-</span>';
  let cls = 'b-grey';
  for (const [c, list] of Object.entries(BADGE)) if (list.includes(v)) cls = 'b-' + c;
  if (v === 'Critical' || v === 'CRITICAL') cls += ' b-pulse';
  // priority/infection overrides where a word means different severities
  const overrides = {Low: 'b-green', Medium: 'b-amber', High: 'b-red', Consumption: 'b-amber', 'Transfer Out': 'b-grey'};
  if (overrides[v] && !['Critical', 'CRITICAL'].includes(v)) cls = overrides[v];
  return `<span class="badge ${cls}">${esc(v)}</span>`;
}
const fmtDate = (v) => esc(v ? String(v).slice(0, 10) : '-');
const bar = (pct) => `<div style="display:flex;gap:8px;align-items:center"><div class="bar ${pct >= 90 ? 'hot' : ''}" style="flex:1">
  <div style="width:${Math.min(pct, 100)}%"></div></div><span style="font-family:var(--font-mono);font-size:12px">${pct}%</span></div>`;

/* ---------- lookups ---------- */
const _lk = {};
async function lookup(name, fresh = false) {
  if (!_lk[name] || fresh) _lk[name] = await api(`/api/lookup/${name}`);
  return _lk[name];
}
const optionsHtml = (opts, selected = '', blank = null) =>
  (blank !== null ? `<option value="">${esc(blank)}</option>` : '') +
  opts.map((o) => {
    const v = typeof o === 'object' ? o.value : o; const l = typeof o === 'object' ? o.label : o;
    return `<option value="${esc(v)}" ${String(v) === String(selected ?? '') ? 'selected' : ''}>${esc(l)}</option>`;
  }).join('');

/* ---------- generic form modal ---------- */
async function formModal({title, fields, values = {}, submitLabel = 'Save', onSubmit}) {
  let html = '<form id="zForm" class="form-grid" novalidate>';
  for (const f of fields) {
    let opts = f.options;
    if (f.optionsUrl) opts = await lookup(f.optionsUrl, true);
    const v = values[f.name] ?? f.default ?? '';
    const req = f.required ? '<span class="req"> *</span>' : '';
    let ctl;
    if (f.type === 'select') {
      ctl = `<select name="${f.name}" ${f.required ? 'required' : ''}>${optionsHtml(opts, v, f.required && v !== '' ? null : (f.blank ?? '-- select --'))}</select>`;
    } else if (f.type === 'textarea') {
      ctl = `<textarea name="${f.name}" rows="3" ${f.maxlength ? `maxlength="${f.maxlength}"` : ''}>${esc(v)}</textarea>`;
    } else {
      ctl = `<input name="${f.name}" type="${f.type || 'text'}" value="${esc(String(v).slice(0, f.type === 'date' ? 10 : 400))}"
        ${f.required ? 'required' : ''} ${f.min !== undefined ? `min="${f.min}"` : ''} ${f.max !== undefined ? `max="${f.max}"` : ''}
        ${f.maxlength ? `maxlength="${f.maxlength}"` : ''} ${f.placeholder ? `placeholder="${esc(f.placeholder)}"` : ''}>`;
    }
    html += `<div class="${f.full || f.type === 'textarea' ? 'full' : ''}"><label>${esc(f.label)}${req}</label>${ctl}</div>`;
  }
  html += '</form>';
  const o = openModal(title, html, {footer:
    `<button class="btn" data-cancel type="button">Cancel</button><button class="btn primary" data-save type="button">
     <i class="fa-solid fa-floppy-disk"></i> ${esc(submitLabel)}</button>`});
  const form = o.querySelector('#zForm');
  o.querySelector('[data-cancel]').onclick = closeModal;
  const save = async () => {
    for (const f of fields) {                       // client-side required check (server re-validates)
      const el = form.elements[f.name];
      if (f.required && !String(el.value).trim()) { toast(`${f.label} is required`, 'error'); el.focus(); return; }
    }
    const data = Object.fromEntries(new FormData(form).entries());
    const btn = o.querySelector('[data-save]'); btn.disabled = true;
    try { await onSubmit(data); closeModal(); }
    catch (e) { toast(e.message, 'error'); btn.disabled = false; }
  };
  o.querySelector('[data-save]').onclick = save;
  form.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.tagName !== 'TEXTAREA') { e.preventDefault(); save(); } });
  form.querySelector('input,select,textarea')?.focus();
}

/* ---------- DataPage: searchable, filterable, paginated CRUD table ---------- */
class DataPage {
  constructor(cfg) {
    this.cfg = Object.assign({perPage: 10, canEdit: true, canDelete: true, readOnly: false, rowActions: [], extraButtons: []}, cfg);
    this.root = document.querySelector(cfg.mount);
    this.state = {page: 1, q: '', filters: {}};
    this.rows = [];
    this.build();
    this.load();
  }

  async build() {
    const c = this.cfg;
    this.root.innerHTML = `
      <div class="toolbar">
        <div class="search"><i class="fa-solid fa-magnifying-glass"></i>
          <input type="search" placeholder="${esc(c.searchPlaceholder || 'Search...')}" data-q></div>
        <span data-filters style="display:contents"></span>
        ${c.extraButtons.map((b, i) => `<button class="btn" data-extra="${i}"><i class="fa-solid ${b.icon}"></i> ${esc(b.label)}</button>`).join('')}
        ${c.readOnly ? '' : `<button class="btn primary" data-add><i class="fa-solid fa-plus"></i> Add ${esc(c.title)}</button>`}
      </div>
      <div class="table-wrap"><table><thead><tr>${c.columns.map((x) => `<th>${esc(x.label)}</th>`).join('')}
        <th></th></tr></thead><tbody data-body></tbody></table></div>
      <div class="pager"><span data-info></span><div class="btns">
        <button class="btn sm" data-prev><i class="fa-solid fa-chevron-left"></i> Prev</button>
        <button class="btn sm" data-next>Next <i class="fa-solid fa-chevron-right"></i></button></div></div>`;
    const $ = (s) => this.root.querySelector(s);
    let t;
    $('[data-q]').addEventListener('input', (e) => {
      clearTimeout(t); t = setTimeout(() => { this.state.q = e.target.value.trim(); this.state.page = 1; this.load(); }, 280);
    });
    $('[data-prev]').onclick = () => { if (this.state.page > 1) { this.state.page--; this.load(); } };
    $('[data-next]').onclick = () => { if (this.state.page < this.pages) { this.state.page++; this.load(); } };
    $('[data-add]')?.addEventListener('click', () => this.openForm());
    this.root.querySelectorAll('[data-extra]').forEach((b) =>
      b.addEventListener('click', () => c.extraButtons[+b.dataset.extra].onClick(this)));

    for (const f of c.filters || []) {                 // build filter dropdowns
      const sel = document.createElement('select');
      sel.setAttribute('aria-label', f.label);
      const opts = f.optionsUrl ? await lookup(f.optionsUrl, true) : f.options;
      sel.innerHTML = optionsHtml(opts, '', `All ${f.label}`);
      sel.onchange = () => { this.state.filters[f.name] = sel.value; this.state.page = 1; this.load(); };
      $('[data-filters]').appendChild(sel);
    }
    this.root.querySelector('[data-body]').addEventListener('click', (e) => {
      const b = e.target.closest('button[data-act]'); if (!b) return;
      const row = this.rows[+b.dataset.i]; const act = b.dataset.act;
      if (act === 'view') c.onView(row, this);
      else if (act === 'edit') this.openForm(row);
      else if (act === 'del') this.remove(row);
      else c.rowActions[+act.slice(1)].onClick(row, this);
    });
  }

  async load() {
    const c = this.cfg; const s = this.state;
    const p = new URLSearchParams({page: s.page, per_page: c.perPage});
    if (s.q) p.set('q', s.q);
    for (const [k, v] of Object.entries(s.filters)) if (v) p.set(k, v);
    try {
      const d = await api(`${c.endpoint}?${p}`);
      this.rows = d.rows; this.total = d.total;
      this.pages = Math.max(1, Math.ceil(d.total / c.perPage));
      this.render();
    } catch (e) { toast(e.message, 'error'); }
  }

  render() {
    const c = this.cfg; const body = this.root.querySelector('[data-body]');
    if (!this.rows.length) {
      body.innerHTML = `<tr><td colspan="${c.columns.length + 1}" class="empty"><i class="fa-solid fa-folder-open"></i> No records found.</td></tr>`;
    } else {
      body.innerHTML = this.rows.map((r, i) => {
        const cells = c.columns.map((col) => {
          const v = r[col.key];
          let out = col.fmt ? col.fmt(v, r) : col.badge ? badge(v) : esc(v ?? '-');
          return `<td>${out}</td>`;
        }).join('');
        const acts = [];
        if (c.onView) acts.push(`<button class="btn sm icon" data-act="view" data-i="${i}" title="View"><i class="fa-solid fa-eye"></i></button>`);
        c.rowActions.forEach((a, k) => { if (!a.show || a.show(r)) acts.push(
          `<button class="btn sm icon" data-act="a${k}" data-i="${i}" title="${esc(a.title)}"><i class="fa-solid ${a.icon}"></i></button>`); });
        if (!c.readOnly && c.canEdit) acts.push(`<button class="btn sm icon" data-act="edit" data-i="${i}" title="Edit"><i class="fa-solid fa-pen"></i></button>`);
        if (!c.readOnly && c.canDelete) acts.push(`<button class="btn sm icon danger" data-act="del" data-i="${i}" title="Delete"><i class="fa-solid fa-trash"></i></button>`);
        return `<tr>${cells}<td class="actions">${acts.join('')}</td></tr>`;
      }).join('');
    }
    const from = this.total ? (this.state.page - 1) * c.perPage + 1 : 0;
    this.root.querySelector('[data-info]').textContent =
      `Showing ${from}-${Math.min(this.state.page * c.perPage, this.total)} of ${this.total} - page ${this.state.page}/${this.pages}`;
    this.root.querySelector('[data-prev]').disabled = this.state.page <= 1;
    this.root.querySelector('[data-next]').disabled = this.state.page >= this.pages;
  }

  openForm(row) {
    const c = this.cfg; const editing = !!row;
    const values = editing ? row : Object.fromEntries((c.fields || []).filter((f) => f.defaultToday).map((f) => [f.name, todayStr()]));
    formModal({
      title: `${editing ? 'Edit' : 'Add'} ${c.title}`, fields: c.fields, values,
      submitLabel: editing ? 'Update' : 'Create',
      onSubmit: async (data) => {
        const r = editing ? await api(`${c.endpoint}/${row[c.idKey]}`, {method: 'PUT', body: data})
                          : await api(c.endpoint, {method: 'POST', body: data});
        toast(r.message); await this.load(); c.onChange?.(this);
      }});
  }

  async remove(row) {
    const c = this.cfg;
    if (!(await confirmDialog(`Delete ${c.title.toLowerCase()} "${row[c.nameKey] ?? row[c.idKey]}"? This cannot be undone.`, 'Delete'))) return;
    try { const r = await api(`${c.endpoint}/${row[c.idKey]}`, {method: 'DELETE'}); toast(r.message); await this.load(); c.onChange?.(this); }
    catch (e) { toast(e.message, 'error'); }
  }
}

/* ---------- simple table renderer (reports, modals) ---------- */
function tableHtml(columns, rows, {mini = false, fmt = {}} = {}) {
  if (!rows.length) return '<div class="empty">No data.</div>';
  const head = columns.map((c) => `<th>${esc(c.replace(/_/g, ' '))}</th>`).join('');
  const body = rows.map((r) => `<tr>${columns.map((c) => {
    const v = r[c]; const f = fmt[c];
    return `<td>${f ? f(v, r) : (typeof v === 'string' && /^(CRITICAL|LOW|OVERCROWDED|NEAR CAPACITY|AVAILABLE)$/.test(v)) ? badge(v) : esc(v ?? '-')}</td>`;
  }).join('')}</tr>`).join('');
  return `<div class="table-wrap"><table class="${mini ? 'mini' : ''}"><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table></div>`;
}

/* ---------- counters ---------- */
function countUp(el, target, ms = 900) {
  const start = performance.now();
  const step = (t) => {
    const k = Math.min(1, (t - start) / ms);
    el.textContent = Math.round(target * (1 - Math.pow(1 - k, 3))).toLocaleString();
    if (k < 1) requestAnimationFrame(step);
  };
  requestAnimationFrame(step);
}

/* ---------- alerts (bell + low-stock toast) ---------- */
async function loadAlerts() {
  try { return await api('/api/alerts'); } catch (e) { return {alerts: [], counts: {critical: 0, warning: 0}}; }
}
function alertItemHtml(a) {
  return `<div class="alert-item ${a.level}"><i class="fa-solid ${a.icon}"></i><div><strong>${esc(a.title)}</strong><span>${esc(a.detail)}</span></div></div>`;
}
async function initAlertBell() {
  const bell = document.getElementById('bell'); if (!bell) return;
  const panel = document.getElementById('alertPanel');
  const d = await loadAlerts();
  const total = d.counts.critical + d.counts.warning;
  bell.querySelector('.count').textContent = total; bell.querySelector('.count').style.display = total ? '' : 'none';
  panel.innerHTML = `<div style="padding:12px 14px;font:600 13px var(--font-head);letter-spacing:.1em;border-bottom:1px solid var(--line)">
    THREAT & RESOURCE ALERTS (${d.counts.critical} CRITICAL / ${d.counts.warning} WARNING)</div>` +
    (d.alerts.length ? d.alerts.map(alertItemHtml).join('') : '<div class="empty">All clear.</div>');
  bell.onclick = (e) => { e.stopPropagation(); panel.classList.toggle('open'); };
  document.addEventListener('click', (e) => { if (!panel.contains(e.target)) panel.classList.remove('open'); });
  if (d.counts.critical && !sessionStorage.getItem('zasms_warned')) {          // low-stock warning notification
    sessionStorage.setItem('zasms_warned', '1');
    toast(`${d.counts.critical} critical alerts: low stock / medical threats. Open the bell for details.`, 'warn');
  }
}

document.addEventListener('DOMContentLoaded', () => {
  initAlertBell();
  document.getElementById('menuBtn')?.addEventListener('click', () => document.getElementById('sidebar').classList.toggle('open'));
});
