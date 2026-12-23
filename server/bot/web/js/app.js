'use strict';

const WORD = { run: '실행 중', idle: '대기', slow: '보고 지연', lost: '끊김' };
const CLS = { run: 'good', idle: 'faint', slow: 'warn', lost: 'bad' };
const COLOR = { run: 'var(--accent)', idle: 'var(--idle)', slow: 'var(--warn)', lost: 'var(--bad)' };
const SUITE_WORD = { pending: '대기', assigned: '배정', running: '실행 중', passed: '통과', failed: '실패', lost: '끊김', stopped: '중지' };
const SUITE_CLS = { pending: 'faint', assigned: 'run', running: 'run', passed: 'good', failed: 'bad', lost: 'warn', stopped: 'faint' };
const PAGE = 12;

const $ = id => document.getElementById(id);
const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const num = value => Number(value || 0).toLocaleString('ko-KR');
const CLASSES = ['전사', '도적', '주술사', '도사'];
const CLASS_KEY = { '전사': 'w', '도적': 'r', '주술사': 'm', '도사': 'p' };
const clock = seconds => {
  const total = Math.max(0, Math.round(seconds || 0));
  const h = Math.floor(total / 3600), m = Math.floor(total / 60) % 60, s = total % 60;
  const pad = v => String(v).padStart(2, '0');
  return h ? `${h}:${pad(m)}:${pad(s)}` : `${pad(m)}:${pad(s)}`;
};
const local = iso => iso ? new Date(iso).toLocaleString('ko-KR', { hour12: false }) : '-';
const laneProgress = p => [
  `작업 ${num(p.done)}개 끝`,
  p.job ? `지금 ${esc(p.job)} · 씨드 ${p.seed}${p.span ? ` · ${clock(p.clock / 1000)} / ${clock(p.span / 1000)}` : ''}` : '',
  p.hooks ? `<span class="bad">hook ${num(p.hooks)} · ${esc(p.hook)}</span>` : '',
].filter(Boolean).join(' · ');
const kind = name => name.startsWith('goal:') ? 'goal' : name.startsWith('action:') ? 'action' : 'packet';

const store = {
  get(key, fallback) { try { const v = localStorage.getItem(key); return v === null ? fallback : JSON.parse(v); } catch { return fallback; } },
  set(key, value) { try { localStorage.setItem(key, JSON.stringify(value)); } catch { } },
};

const TWEEN_MS = 2000;
const tweens = new Map();

function frame(now) {
  tweens.forEach((t, el) => {
    const p = Math.min(1, (now - t.start) / TWEEN_MS);
    t.now = t.to.map((v, i) => t.from[i] + (v - t.from[i]) * p);
    const html = t.format(t.now);
    if (el.innerHTML !== html)
      el.innerHTML = html;
    if (p >= 1)
      t.done = true;
  });
  if ([...tweens.values()].some(t => !t.done))
    requestAnimationFrame(frame);
}

function count(id, values, format) {
  const el = $(id);
  const prev = tweens.get(el);
  if (!values.every(Number.isFinite) || !prev || prev.now.length !== values.length || !prev.now.every(Number.isFinite)) {
    tweens.set(el, { from: values, to: values, now: values, start: 0, format, done: true });
    el.innerHTML = values.every(Number.isFinite) ? format(values) : '-';
    return;
  }
  if (prev.to.every((v, i) => v === values[i]))
    return;
  const idle = [...tweens.values()].every(t => t.done);
  tweens.set(el, { from: prev.now, to: values, now: prev.now, start: performance.now(), format, done: false });
  if (idle)
    requestAnimationFrame(frame);
}

const pair = values => `${num(Math.round(values[0]))}<span>/</span>${num(Math.round(values[1]))}`;
const whole = values => num(Math.round(values[0]));

function sync(host, items, key, make, update) {
  [...host.children].filter(e => e.dataset.key === undefined).forEach(e => e.remove());
  const old = new Map([...host.children].map(e => [e.dataset.key, e]));
  items.forEach((item, i) => {
    const k = String(key(item, i));
    let el = old.get(k);
    const fresh = !el;
    if (fresh) {
      el = make(item);
      el.dataset.key = k;
    } else {
      old.delete(k);
    }
    if (host.children[i] !== el)
      host.insertBefore(el, host.children[i] || null);
    if (fresh)
      el.getBoundingClientRect();
    update(el, item, i);
  });
  old.forEach(e => e.remove());
}

const S = {
  state: null,
  clock: { id: null, base: 0, at: 0, live: false, shown: 0, duration: 0, kind: null },
  catalog: null,
  selected: new Set(store.get('fb.cluster.selected', [])),
  search: '',
  view: 'integration',
  loadRun: null,
  charts: {},
  fleets: {},
  hunters: [],
  hunt: { query: '', kind: 'all', classes: new Set(CLASSES), min: 0, max: 99, open: new Set(), more: new Set() },
  bots: { unit: null, member: 0 },
  hooks: { run: null, total: -1, rows: [], picked: null, loading: false },
};

async function api(path, body) {
  const options = body === undefined ? {} : { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) };
  const res = await fetch(path, options);
  const json = await res.json().catch(() => ({}));
  if (!res.ok)
    throw new Error(json.error || res.statusText);
  return json;
}

function notice(id, text, bad) {
  const box = $(id);
  box.hidden = !text;
  box.textContent = text || '';
  box.classList.toggle('bad', !!bad);
}

function fleet(host, mode) {
  host.innerHTML = `<div class="fleet"><div class="fleet-top"><span>${mode === 'load' ? 'Agent별 봇 수' : 'Agent 상태'}</span>
<span>${mode === 'load' ? '<span class="scale">봇 0<b></b><span data-max>0</span></span>' : '칸 하나가 Agent 한 대 · 누르면 아래 목록에서 찾음'}</span></div><div class="cells"></div></div>
<div class="labels">${[['all', '전체'], ['run', '실행 중'], ['idle', '대기'], ['slow', '보고 지연'], ['lost', '끊김']].map(([key, word]) =>
    `<button class="lbl${key === 'all' ? ' on' : ''}" data-filter="${key}">${key === 'all' ? '' : `<i style="background:${COLOR[key]}"></i>`}${word}<em data-count="${key}"></em></button>`).join('')}
<input class="search" placeholder="Agent 이름 또는 호스트 검색" aria-label="Agent 검색"></div>
<div class="tbl"><table><thead><tr>${mode === 'load'
    ? '<th>Agent</th><th>호스트</th><th>상태</th><th class="num">봇 / 몫</th><th class="num">용량</th><th>계정 범위</th><th class="num">마지막 보고</th><th></th>'
    : '<th>Agent</th><th>호스트</th><th>상태</th><th class="num">자리</th><th>맡은 스위트</th><th>인스턴스 자리</th><th class="num">마지막 보고</th><th></th>'}</tr></thead><tbody></tbody></table></div>
<div class="foot"><span data-range></span><span class="pager"><button class="btn sm" data-prev>이전</button><button class="btn sm" data-next>다음</button></span></div>`;

  const cells = host.querySelector('.cells');
  const rows = host.querySelector('tbody');
  const search = host.querySelector('.search');
  const filters = host.querySelector('.labels');
  let filter = 'all', page = 0, picked = null, agents = [];

  const list = () => agents.filter(a => (filter === 'all' || a.state === filter) &&
    `${a.name} ${a.host}`.toLowerCase().includes(search.value.trim().toLowerCase()));

  const render = () => {
    const all = list();
    page = Math.min(page, Math.max(0, Math.ceil(all.length / PAGE) - 1));
    const shown = all.slice(page * PAGE, page * PAGE + PAGE);
    rows.innerHTML = shown.map(a => {
      const mark = picked === a.id ? ' style="background:var(--accent-soft)"' : '';
      const seen = a.state === 'lost' ? '-' : `${a.seen}초 전`;
      const quit = a.state === 'lost' ? '' : `<button class="btn sm" data-quit="${a.id}">종료</button>`;
      const work = a.batch.length ? (a.batch.length === 1 ? a.batch[0] : `${a.batch[0]} 외 ${a.batch.length - 1}`) : '—';
      return mode === 'load'
        ? `<tr${mark}><td class="mono">${esc(a.name)}</td><td class="mono faint">${esc(a.host)}</td><td class="${CLS[a.state]}">${WORD[a.state]}${a.excluded ? ' · 제외' : ''}</td><td class="num">${num(a.bots)} / ${num(a.users)}</td><td class="num">${num(a.max)}</td><td class="mono faint">${num(a.process * 1000000)}~</td><td class="num">${seen}</td><td>${quit}</td></tr>`
        : `<tr${mark}><td class="mono">${esc(a.name)}</td><td class="mono faint">${esc(a.host)}</td><td class="${CLS[a.state]}">${WORD[a.state]}</td><td class="num">${a.seats}</td><td class="mono" title="${esc(a.batch.join(', '))}">${esc(work)}</td><td class="mono faint">${a.seat_base + 1}~${a.seat_base + a.seats + 1}</td><td class="num">${seen}</td><td>${quit}</td></tr>`;
    }).join('');
    host.querySelector('[data-range]').textContent = all.length ? `${page * PAGE + 1}–${page * PAGE + shown.length} / ${all.length}대` : '조건에 맞는 Agent가 없습니다';
    host.querySelector('[data-prev]').disabled = page === 0;
    host.querySelector('[data-next]').disabled = (page + 1) * PAGE >= all.length;
    cells.querySelectorAll('i').forEach(c => c.classList.toggle('sel', Number(c.dataset.id) === picked));
  };

  filters.addEventListener('click', e => {
    const button = e.target.closest('[data-filter]');
    if (!button)
      return;
    filter = button.dataset.filter;
    page = 0;
    filters.querySelectorAll('[data-filter]').forEach(x => x.classList.toggle('on', x === button));
    render();
  });
  search.addEventListener('input', () => { page = 0; render(); });
  cells.addEventListener('click', e => {
    const cell = e.target.closest('i');
    if (!cell)
      return;
    picked = Number(cell.dataset.id);
    filter = 'all';
    search.value = '';
    filters.querySelectorAll('[data-filter]').forEach(x => x.classList.toggle('on', x.dataset.filter === 'all'));
    page = Math.floor(agents.findIndex(a => a.id === picked) / PAGE);
    render();
  });
  rows.addEventListener('click', async e => {
    const button = e.target.closest('[data-quit]');
    if (!button)
      return;
    button.disabled = true;
    try { await api(`/api/agents/${button.dataset.quit}/quit`, {}); } catch (error) { button.disabled = false; }
  });
  host.querySelector('[data-prev]').addEventListener('click', () => { page--; render(); });
  host.querySelector('[data-next]').addEventListener('click', () => { page++; render(); });

  return list => {
    agents = list;
    const peak = Math.max(1, ...agents.map(a => a.bots));
    filters.querySelectorAll('[data-count]').forEach(e => e.textContent = e.dataset.count === 'all' ? agents.length : agents.filter(a => a.state === e.dataset.count).length);
    const max = host.querySelector('[data-max]');
    if (max)
      max.textContent = num(peak);
    sync(cells, agents, a => a.id, a => {
      const cell = document.createElement('i');
      cell.dataset.id = a.id;
      return cell;
    }, (cell, a) => {
      cell.className = a.state;
      cell.style.opacity = mode === 'load' && a.state === 'run' ? (0.25 + 0.75 * a.bots / peak).toFixed(2) : '';
      cell.title = `${a.name} · ${a.host} · ${WORD[a.state]}${mode === 'load' ? ` · 봇 ${a.bots}` : ` · 자리 ${a.seats}`}`;
    });
    render();
  };
}

function fleetSummary(agents) {
  return ['run', 'idle', 'slow', 'lost'].map(k => `<span><i style="background:${COLOR[k]}"></i>${WORD[k]} ${agents.filter(a => a.state === k).length}</span>`).join('');
}

function statsRows(rows, columns) {
  if (!rows.length)
    return `<tr><td colspan="${columns}" class="empty">아직 기록이 없습니다</td></tr>`;
  return rows;
}

function renderCatalog() {
  const catalog = S.catalog;
  if (!catalog)
    return;
  const known = new Set(catalog.suites.map(s => s.name));
  S.selected = new Set([...S.selected].filter(n => known.has(n)));
  store.set('fb.cluster.selected', [...S.selected]);

  const labels = {};
  catalog.suites.forEach(s => s.labels.concat(s.serial ? ['serial'] : []).forEach(l => (labels[l] = labels[l] || []).push(s.name)));
  $('i-labels').innerHTML = Object.entries(labels).map(([label, names]) => {
    const count = names.filter(n => S.selected.has(n)).length;
    const mark = count === 0 ? '' : count === names.length ? 'on' : 'some';
    return `<button class="lbl${mark ? ' on' : ''}" data-label="${esc(label)}"><span class="box ${mark}"></span>${esc(label)}<em>${names.length}</em></button>`;
  }).join('');

  const query = S.search.trim().toLowerCase();
  const rows = catalog.suites.map((s, i) => [s, i]).filter(([s]) => !query || s.name.toLowerCase().includes(query));
  $('i-suites').innerHTML = rows.map(([s, i]) => `<tr class="pick" data-suite="${esc(s.name)}"><td><span class="box${S.selected.has(s.name) ? ' on' : ''}"></span></td>
<td><div class="file"><i>${String(i + 1).padStart(2, '0')}</i>${esc(s.name)}</div>${s.error ? `<div class="desc bad">${esc(s.error)}</div>` : ''}</td>
<td>${s.labels.map(l => `<span class="tag">${esc(l)}</span>`).join('')}</td><td class="num">${s.bots}</td>
<td><span class="mode${s.serial ? ' serial' : ''}">${s.serial ? 'serial' : 'parallel'}</span>${s.extra_slot ? ' <span class="tag">extra</span>' : ''}</td></tr>`).join('');

  $('i-tab-pick').textContent = `${S.selected.size} / ${catalog.suites.length}`;
  const loaded = `${local(catalog.loaded_at)} 읽음 · 스위트 ${catalog.suites.length}개${catalog.files.some(f => f.error) ? ' · 가중치 파일 오류' : ''}`;
  $('i-loaded').textContent = loaded;
  $('l-loaded').textContent = loaded;
  $('footer-rev').textContent = `catalog r${catalog.revision}`;
  updateIntegrationButtons();
}

function updateIntegrationButtons() {
  const run = S.state && S.state.run;
  const active = !!run && run.state !== 'done';
  $('i-start').disabled = active || S.selected.size === 0;
  $('i-start').textContent = `선택한 ${S.selected.size}개 스위트 실행`;
  $('i-stop').disabled = !(active && run.kind === 'integration' && run.state === 'running');
  $('i-reload').disabled = active;
  $('l-reload').disabled = active;
}

function renderIntegration() {
  const state = S.state;
  const agents = state.agents;
  const run = state.run && state.run.kind === 'integration' ? state.run : null;
  const live = agents.filter(a => a.state !== 'lost');

  count('i-agents', [live.length], whole);
  $('i-fleet').innerHTML = fleetSummary(agents);
  count('i-seats', [agents.filter(a => a.state === 'run').length, live.reduce((t, a) => t + a.seats, 0)], pair);
  $('i-tab-agents').textContent = agents.length;
  S.fleets.ia(agents);

  const suites = run ? run.suites : [];
  const done = suites.filter(s => ['passed', 'failed', 'lost', 'stopped'].includes(s.state));
  const passed = suites.filter(s => s.state === 'passed').length;
  const failed = suites.filter(s => s.state === 'failed' || s.state === 'lost');
  const running = suites.filter(s => s.state === 'running' || s.state === 'assigned').length;
  const pending = suites.filter(s => s.state === 'pending').length;
  const lanes = suites.filter(s => s.progress && s.progress.jobs).map(s => s.progress);
  const jobs = lanes.reduce((most, p) => Math.max(most, p.jobs), 0);
  const finished = lanes.reduce((t, p) => t + p.done, 0);
  const underway = lanes.reduce((t, p) => t + (p.span ? p.clock / p.span : 0), 0);
  const hooks = lanes.reduce((t, p) => t + (p.hooks || 0), 0);
  const worked = jobs ? ` · 작업 ${num(finished)}/${num(jobs)}` : '';
  const hooked = jobs ? ` · hook ${num(hooks)}` : '';
  count('i-progress', [done.length, suites.length], pair);
  $('i-meter').style.width = jobs ? `${(finished + underway) / jobs * 100}%` : suites.length ? `${(done.length - failed.length) / suites.length * 100}%` : '0%';
  $('i-meter-bad').style.width = suites.length ? `${failed.length / suites.length * 100}%` : '0%';
  $('i-progress-sub').textContent = run ? `실행 중 ${running} · 대기 ${pending}${worked}` : '-';
  count('i-result', [passed, failed.length], pair);
  $('i-result-sub').textContent = run ? `중지 ${suites.filter(s => s.state === 'stopped').length} · 재시도 ${suites.reduce((t, s) => t + s.attempts, 0)}${hooked}` : '-';
  $('i-result-sub').classList.toggle('bad', hooks > 0);
  const packets = run ? run.stats.filter(r => kind(r.name) === 'packet') : [];
  count('i-requests', [packets.reduce((t, r) => t + r.count, 0), packets.reduce((t, r) => t + r.failures, 0)], pair);
  $('i-started').textContent = run ? `${local(run.started_at)} 시작 · ${run.id}` : '-';

  $('i-tab-plan').textContent = run ? `${done.length} / ${suites.length}` : '';
  $('i-plan-note').textContent = run ? `${done.length} / ${suites.length}개 종료 · ${run.state === 'done' ? '끝남' : running ? '진행 중' : '대기 중'}${worked}${hooked}` : '-';
  $('i-plan-meter').style.width = $('i-meter').style.width;
  $('i-plan-meter-bad').style.width = $('i-meter-bad').style.width;
  document.querySelector('[data-tabs="itab"] [data-tab="plan"]').classList.toggle('live', !!run && run.state !== 'done');
  if (suites.length) {
    const order = new Map((S.catalog ? S.catalog.suites : []).map((s, i) => [s.name, [i + 1, s]]));
    sync($('i-plan'), suites, s => s.name, () => {
      const row = document.createElement('tr');
      row.innerHTML = '<td><span class="phase"></span><span class="order"></span></td><td><div class="file"></div><div class="desc"></div><div class="desc"></div></td><td></td><td class="mono"></td><td class="num"></td><td class="num"></td>';
      return row;
    }, (row, s) => {
      const [index, info] = order.get(s.name) || [0, null];
      const cells = row.children;
      row.classList.toggle('active', s.state === 'running' || s.state === 'assigned');
      cells[0].firstChild.className = `phase ${s.serial ? 'serial' : 'parallel'}`;
      cells[0].firstChild.textContent = s.serial ? 'SERIAL' : 'PARALLEL';
      cells[0].lastChild.textContent = index ? `#${index}` : '';
      cells[1].firstChild.textContent = s.name;
      cells[1].children[1].textContent = info ? `${info.bots}봇${info.extra_slot ? ' · extra' : ''}${info.labels.length ? ` · ${info.labels.join(', ')}` : ''}` : '';
      const told = s.progress && s.progress.jobs ? laneProgress(s.progress) : '';
      if (cells[1].lastChild.innerHTML !== told)
        cells[1].lastChild.innerHTML = told;
      cells[2].className = `state ${SUITE_CLS[s.state]}`;
      cells[2].textContent = SUITE_WORD[s.state] || s.state;
      cells[3].textContent = s.agent_name || '—';
      cells[4].textContent = s.attempts;
      cells[5].textContent = s.seconds ? `${s.seconds}초` : '-';
    });
  } else {
    $('i-plan').innerHTML = statsRows([], 6);
  }

  $('i-tab-results').textContent = run ? packets.length : '';
  $('i-stats').innerHTML = statsRows(packets.map(r => `<tr><td class="mono">${esc(r.name)}</td><td class="num">${num(r.count)}</td><td class="num${r.failures ? ' bad' : ''}">${num(r.failures)}</td>
<td class="num">${num(r.avg)}</td><td class="num">${num(r.p50)}</td><td class="num">${num(r.p95)}</td><td class="num">${num(r.p99)}</td><td class="num">${num(r.max)}</td></tr>`).join(''), 8);

  $('i-tab-errors').textContent = failed.length || '';
  if (failed.length) {
    sync($('i-errors'), failed, s => s.name, () => {
      const item = document.createElement('details');
      item.innerHTML = '<summary><span class="bad"></span><span></span><span class="faint"></span></summary><pre class="log"></pre>';
      return item;
    }, (item, s) => {
      const parts = item.firstChild.children;
      parts[0].textContent = SUITE_WORD[s.state];
      parts[1].textContent = s.name;
      parts[2].textContent = s.agent_name || '-';
      const log = s.log || '로그 없음';
      if (item.lastChild.textContent !== log)
        item.lastChild.textContent = log;
    });
  } else {
    $('i-errors').innerHTML = '<div class="empty">실패한 스위트가 없습니다</div>';
  }

  renderBots(run);
  renderHooks(run, hooks);

  if (S.catalog && S.catalog.revision !== state.revision)
    loadCatalog();
  updateIntegrationButtons();
}

const HOOK_MARK = { WARRIOR: '전', ROGUE: '적', MAGE: '술', POET: '도' };

async function loadHooks(run, total) {
  const kept = S.hooks;
  if (kept.loading || (kept.run === run.id && kept.total === total))
    return;
  kept.loading = true;
  try {
    const res = await fetch(`/api/runs/${run.id}/hooks.jsonl`);
    const text = res.ok ? await res.text() : '';
    const rows = [];
    for (const line of text.split('\n')) {
      try { if (line.trim()) rows.push(JSON.parse(line)); } catch { }
    }
    if (kept.run !== run.id)
      kept.picked = null;
    Object.assign(kept, { run: run.id, total, rows });
    drawHooks();
  } finally {
    kept.loading = false;
  }
}

function drawHooks() {
  const rows = S.hooks.rows;
  $('i-hooks-empty').hidden = rows.length > 0;
  $('i-hooks').hidden = rows.length === 0;
  if (!rows.length)
    return;
  if (S.hooks.picked === null || S.hooks.picked >= rows.length)
    S.hooks.picked = rows.length - 1;
  $('i-hook-list').innerHTML = rows.map((r, i) => `<tr data-hook="${i}" class="${i === S.hooks.picked ? 'active' : ''}"><td class="mono">${clock((r.t || 0) / 1000)}</td><td class="${r.fails === false ? '' : 'bad'}">${esc(r.rule)}</td><td>${esc(r.scene)} · ${esc(r.asked ?? r.seed)}</td><td>${esc(r.class || '')}</td></tr>`).reverse().join('');
  const r = rows[S.hooks.picked];
  $('i-hook-title').textContent = `${r.rule} · ${r.scene} 씨드 ${r.asked ?? r.seed}`;
  $('i-hook-where').textContent = `${clock((r.t || 0) / 1000)} · 맵 ${r.map} (${r.x}, ${r.y}) · 체력 ${num(r.hp)} · 마력 ${num(r.mp)}${r.error ? ' · 식 오류: ' + r.error : ''}`;
  const tiles = r.tiles || { rows: [], x: 0, y: 0 };
  const cells = tiles.rows.map(line => [...line].map(ch => ({ cls: ch === '#' ? 'wall' : ch === 'W' ? 'warp' : 'floor', text: '' })));
  const put = (x, y, cls, text) => {
    const row = cells[y - tiles.y];
    const cell = row && row[x - tiles.x];
    if (cell)
      Object.assign(cell, { cls: cell.text ? 'both' : cls, text: cell.text ? cell.text + text : text });
  };
  for (const mob of r.mobs || [])
    put(mob.x, mob.y, 'mob', '몹');
  for (const mate of r.crew || [])
    if (mate.map === r.map)
      put(mate.x, mate.y, 'mate', HOOK_MARK[mate.class] || '원');
  put(r.x, r.y, 'me', HOOK_MARK[r.class] || '나');
  const host = $('i-hook-map');
  host.style.gridTemplateColumns = `repeat(${tiles.rows[0] ? tiles.rows[0].length : 1}, 24px)`;
  host.innerHTML = cells.map(row => row.map(c => `<i class="${c.cls}">${esc(c.text)}</i>`).join('')).join('');
  const crew = [{ name: r.bot, class: r.class, map: r.map, x: r.x, y: r.y, hp: r.hp, mp: r.mp, task: r.task, me: true }].concat(r.crew || []);
  $('i-hook-crew').innerHTML = crew.map(m => `<tr><td>${esc(m.class || '')}${m.me ? ' <span class="run">발동</span>' : ''}${m.dead ? ' <span class="bad">사망</span>' : ''}</td><td class="mono">${esc(m.map)} (${esc(m.x)}, ${esc(m.y)})</td><td class="num">${num(m.hp)}</td><td class="num">${num(m.mp)}</td><td>${esc(m.task || '-')}</td></tr>`).join('');
  $('i-hook-offers').innerHTML = (r.offers || []).map(o => `<tr><td class="mono">${esc(String(o.path || '').split('>').slice(-3).join('>'))}</td><td>${esc(o.task || '')}</td><td>${esc(o.action ?? '')}</td><td class="num">${num(Math.round(o.value || 0))}</td></tr>`).join('') || statsRows([], 4);
  $('i-hook-recent').textContent = [`[${r.class}] 최근 행동`].concat(r.recent || []).concat(...(r.crew || []).map(m => [``, `[${m.class}] 최근 행동`].concat(m.recent || []))).join('\n');
}

function renderHooks(run, total) {
  $('i-tab-hooks').textContent = total || '';
  if (run && run.kind === 'integration')
    loadHooks(run, total);
}

const MEMBER_COLORS = ['#4493f8', '#f0883e', '#3fb950', '#a371f7', '#db61a2', '#8d96a0'];
const DOING = {
  hunt: ['사냥', '#4493f8'], aid: ['지원', '#a371f7'], move: ['이동', '#6e7681'], service: ['정비', '#d29922'],
  rest: ['휴식', '#3fb950'], flee: ['도주', '#f85149'], dead: ['사망', '#30363d'], wait: ['대기', '#484f58'],
};
const SKILL_KIND = {
  strike: ['필살기', '#f85149'], heal: ['회복', '#3fb950'], mana: ['마력', '#4493f8'], guard: ['보호', '#d29922'],
  buff: ['강화', '#a371f7'], attack: ['공격', '#f0883e'], swing: ['평타', '#6e7681'], item: ['물약', '#8d96a0'], other: ['기타', '#484f58'],
};
const EVENT_CLS = { death: 'bad', revive: 'good', flee: 'warn', split: 'warn', ground: 'run', map: '', done: 'good', fail: 'bad' };
const short = v => {
  if (v === null || v === undefined || !Number.isFinite(v))
    return '-';
  const a = Math.abs(v);
  return a >= 1e8 ? `${(v / 1e8).toFixed(1)}억` : a >= 1e4 ? `${(v / 1e4).toFixed(1)}만` : a >= 100 ? num(Math.round(v)) : v.toFixed(1);
};
const sum = (list, f) => list.reduce((t, x, i) => t + f(x, i), 0);
const arr = v => Array.isArray(v) ? v : [];
const memberColor = k => MEMBER_COLORS[k % MEMBER_COLORS.length];

function since(series, i) {
  let j = i;
  while (j > 0 && series[i].t - series[j - 1].t <= 60)
    j--;
  return j;
}

function perMinute(series, value) {
  return series.map((p, i) => {
    const j = since(series, i);
    const span = p.t - series[j].t;
    return [p.t, span >= 10 ? (value(p) - value(series[j])) / span * 60 : null];
  });
}

function windowed(series, top, bottom) {
  return series.map((p, i) => {
    const j = since(series, i);
    const below = bottom(p) - bottom(series[j]);
    return [p.t, below > 0 ? (top(p) - top(series[j])) / below : null];
  });
}

function latest(points) {
  for (let i = points.length - 1; i >= 0; i--) {
    if (points[i][1] !== null)
      return points[i][1];
  }
  return null;
}

function units(run) {
  if (!run)
    return [];
  const list = run.suites.flatMap(s => (s.progress && Array.isArray(s.progress.units) ? s.progress.units : []).map(u => Object.assign({}, u, {
    id: `${s.name}#${u.key}`, suite: s.name, members: arr(u.members), running: (s.state === 'running' || s.state === 'assigned') && !u.done,
  })));
  const owner = {};
  list.forEach((u, i) => u.members.forEach(m => { owner[m.name] = i; }));
  const root = list.map((_, i) => i);
  const find = i => root[i] === i ? i : (root[i] = find(root[i]));
  list.forEach((u, i) => u.members.forEach(m => arr(m.mates).forEach(name => {
    if (owner[name] !== undefined)
      root[find(owner[name])] = find(i);
  })));
  const sets = new Map();
  list.forEach((u, i) => {
    const r = find(i);
    sets.set(r, (sets.get(r) || []).concat([u]));
  });
  return [...sets.values()].map(joined);
}

function joined(parts) {
  if (parts.length === 1)
    return parts[0];
  const lead = parts.flatMap(u => u.members).map(m => m.lead).find(Boolean);
  const leads = u => u.members.some(m => m.name === lead) ? 1 : 0;
  parts = parts.slice().sort((a, b) => leads(b) - leads(a));
  const base = parts[0];
  const at = (series, t) => series.reduce((found, p) => p.t <= t ? p : found, series[0]);
  const series = arr(base.series).map(p => ({
    t: p.t,
    m: parts.flatMap((u, i) => {
      const q = i === 0 ? p : at(arr(u.series), p.t);
      return u.members.map((_, k) => (q && q.m[k]) || {});
    }),
  }));
  const each = key => parts.flatMap(u => u.members.map((_, k) => arr(u[key])[k] || []));
  return Object.assign({}, base, {
    id: parts.map(u => u.id).join('+'),
    suite: [...new Set(parts.map(u => u.suite))].join(', '),
    kind: 'group',
    title: parts.map(u => u.title).join(' + '),
    members: parts.flatMap(u => u.members),
    skills: each('skills'),
    band: each('band'),
    series,
    flags: parts.flatMap(u => arr(u.flags)),
    events: parts.flatMap(u => arr(u.events)).sort((a, b) => a.t - b.t),
    watched: Math.max(...parts.map(u => u.watched || 0)),
    done: parts.every(u => u.done),
    running: parts.some(u => u.running),
  });
}

function unitStatus(u) {
  if (u.members.some(m => m.ghost))
    return 'bad';
  if (arr(u.flags).length)
    return 'warn';
  return u.running ? 'good' : 'idle';
}

function grouped(rates, key) {
  return rates.every(r => r[key] === null) ? null : sum(rates, r => r[key] || 0);
}

function memberRates(u) {
  const s = arr(u.series);
  return u.members.map((m, k) => ({
    kills: latest(perMinute(s, p => p.m[k].k)),
    exp: latest(perMinute(s, p => p.m[k].e)),
    strikes: latest(perMinute(s, p => p.m[k].s)),
    heal: latest(perMinute(s, p => p.m[k].h)),
    cast: latest(perMinute(s, p => p.m[k].c)),
    damage: latest(perMinute(s, p => p.m[k].d)),
  }));
}

function renderBots(run) {
  const list = units(run);
  $('i-tab-bots').textContent = list.length || '';
  document.querySelector('[data-tabs="itab"] [data-tab="bots"]').classList.toggle('live', list.some(u => u.running));
  $('i-bots-empty').hidden = list.length > 0;
  $('i-bots').hidden = list.length === 0;
  if (!list.length)
    return;
  if (!list.some(u => u.id === S.bots.unit)) {
    S.bots.unit = list[0].id;
    S.bots.member = 0;
  }
  const u = list.find(x => x.id === S.bots.unit);
  if (S.bots.member >= u.members.length)
    S.bots.member = 0;

  const side = [];
  [['group', '그룹'], ['solo', '솔로']].forEach(([kind, word]) => {
    const part = list.filter(x => x.kind === kind);
    if (!part.length)
      return;
    side.push(`<div class="grp">${word} ${part.length}</div>`);
    part.forEach(x => {
      const status = unitStatus(x);
      const rate = grouped(memberRates(x), 'exp');
      const dot = { bad: 'var(--bad)', warn: 'var(--warn)', good: 'var(--good)', idle: 'var(--idle)' }[status];
      const lead = x.members[0] || {};
      side.push(`<button class="unit" role="tab" data-unit="${esc(x.id)}" aria-selected="${x.id === u.id}"><span class="n"><i class="dot" style="background:${dot}"></i>${esc(x.title)}</span><em class="${status === 'bad' ? 'bad' : status === 'warn' ? 'warn' : ''}">${short(rate)}</em><span class="g">${esc(lead.ground || lead.map || '-')}</span></button>`);
    });
  });
  const sideHtml = side.join('');
  if ($('i-units').innerHTML !== sideHtml)
    $('i-units').innerHTML = sideHtml;

  const rates = memberRates(u);
  const lead = u.members[0] || {};
  const flags = arr(u.flags).map(f => `<span class="flag${f.bad ? ' bad' : ''}">${esc(f.text)}</span>`).join('');
  $('i-unit-top').innerHTML = `<span class="badge${u.kind === 'solo' ? ' solo' : ''}">${u.kind === 'solo' ? '솔로' : `그룹 ${u.members.length}`}</span><b>${esc(u.title)}</b><span class="mono faint" style="font-size:11.5px">${esc(u.suite)}</span>
<span class="where">${esc(lead.ground || '-')}${lead.map ? ` · ${esc(lead.map)}` : ''}</span>${flags}<span class="t">${u.running ? '경과' : '끝남'} ${clock(u.watched / 1000)}</span>`;

  const cast = grouped(rates, 'cast'), heal = grouped(rates, 'heal');
  const cells = [
    ['분당 처치', short(grouped(rates, 'kills')), ''],
    ['분당 경험치', short(grouped(rates, 'exp')), ''],
    ['분당 필살기', short(grouped(rates, 'strikes')), ''],
    ['분당 받은 회복', short(heal), cast > 0 ? `시전량의 ${Math.round(heal / cast * 100)}%` : ''],
    ['분당 피해', short(grouped(rates, 'damage')), ''],
    ['사망 / 도주', `${sum(u.members, m => m.deaths || 0)} / ${sum(u.members, m => m.escapes || 0)}`, ''],
  ];
  $('i-unit-sum').innerHTML = cells.map(([k, v, s]) => `<div><div class="k">${k}</div><div class="v">${v}${s ? `<small>${s}</small>` : ''}</div></div>`).join('');

  const bad = arr(u.events).filter(e => EVENT_CLS[e.kind] === 'bad').length;
  const picked = u.members[S.bots.member];
  const used = arr(arr(u.skills)[S.bots.member]).filter(x => x.n > 0).sort((a, b) => b.n - a.n);
  $('i-unit-members-n').textContent = u.members.length;
  $('i-unit-events-n').textContent = bad || '';
  $('i-unit-skills-n').textContent = used.length || '';

  const legend = u.members.map((m, k) => `<span><i style="background:${memberColor(k)}"></i>${esc(m.name)}</span>`).join('') +
    (u.members.length > 1 ? '<span><i class="dash"></i>그룹 합계</span>' : '') +
    '<span><i style="background:repeating-linear-gradient(90deg,#8d96a0 0 3px,transparent 3px 6px)"></i>시전량(회복)</span>';
  if ($('i-unit-legend').innerHTML !== legend)
    $('i-unit-legend').innerHTML = legend;
  drawUnit(u);
  renderBand(u);

  const members = u.members.map((m, k) => {
    const hp = m.max_hp ? Math.round(m.hp / m.max_hp * 100) : 0, mp = m.max_mp ? Math.round(m.mp / m.max_mp * 100) : 0;
    const color = m.ghost || hp < 30 ? 'var(--bad)' : hp < 60 ? 'var(--warn)' : 'var(--good)';
    const doing = DOING[m.doing] || DOING.wait;
    const r = rates[k];
    const nums = [['처치/분', r.kills], ['경험치/분', r.exp], ['필살기/분', r.strikes], ['받은 회복/분', r.heal], ['피해/분', r.damage]]
      .map(([label, v]) => `<div><div class="k">${label}</div><div class="v${!v ? ' zero' : ''}">${short(v)}</div></div>`).join('');
    const where = [m.ground, m.map].filter(Boolean).map(esc).join(' · ') || '-';
    return `<div class="mcard"><div class="hd"><i class="dot" style="background:${memberColor(k)}"></i><b>${esc(m.name)}</b><span class="who">${esc(m.profile)} · ${esc(m.class)} · Lv ${m.level}</span>
<span class="task" style="box-shadow:inset 2px 0 0 ${doing[1]}">${doing[0]}${m.task ? ` · ${esc(m.task)}` : ''}</span></div>
<div class="loc">${where}</div>
<div class="vitals"><div class="vital">HP<span>${m.ghost ? '유령' : `${hp}%`}</span><div class="g"><i style="width:${hp}%;background:${color}"></i></div></div>
<div class="vital">MP<span>${mp}%</span><div class="g"><i style="width:${mp}%;background:var(--accent)"></i></div></div></div>
<div class="nums">${nums}</div></div>`;
  }).join('');
  if ($('i-unit-members').innerHTML !== members)
    $('i-unit-members').innerHTML = members;

  const chips = u.members.map((m, k) => `<button class="lbl${k === S.bots.member ? ' on' : ''}" data-member="${k}"><i style="background:${memberColor(k)}"></i>${esc(m.name)}<em>${esc(m.profile)}</em></button>`).join('');
  if ($('i-unit-pick').innerHTML !== chips)
    $('i-unit-pick').innerHTML = chips;
  const minutes = Math.max(u.watched / 60000, 1 / 60);
  $('i-unit-skill-note').textContent = picked ? `${picked.name} · ${picked.profile} · ${clock(u.watched / 1000)} 동안 쓴 기술·물약 ${used.length}종 · 많이 쓴 순` : '-';
  const top = Math.max(1, ...used.map(x => x.n));
  $('i-unit-skills').innerHTML = used.length ? used.map(x => {
    const kind = SKILL_KIND[x.kind] || SKILL_KIND.other;
    return `<tr><td class="k"><i style="background:${kind[1]}"></i>${esc(x.name)}</td><td class="faint">${kind[0]}</td><td class="num">${num(x.n)}</td><td class="num">${(x.n / minutes).toFixed(1)}</td><td><span class="heat" style="width:${Math.max(4, Math.round(220 * x.n / top))}px;background:${kind[1]}"></span></td></tr>`;
  }).join('') : '<tr><td colspan="5" class="empty">아직 쓴 기술이 없습니다</td></tr>';

  const events = arr(u.events).slice().reverse();
  $('i-unit-events').innerHTML = events.length ? events.map(e => `<div class="ev ${EVENT_CLS[e.kind] || ''}"><span class="t">${clock(e.t)}</span><div><b>${esc(e.text)}</b>${e.sub ? `<em>${esc(e.sub)}</em>` : ''}</div></div>`).join('') :
    '<div class="empty">아직 사건이 없습니다</div>';
}

function drawUnit(u) {
  if (!window.echarts || $('b1').offsetWidth === 0)
    return;
  const s = arr(u.series);
  const xAxis = {
    type: 'value', min: 'dataMin', max: 'dataMax', splitLine: { show: false }, axisLine: { lineStyle: { color: '#30363d' } }, axisTick: { show: false },
    axisLabel: { color: '#6e7681', fontSize: 11, formatter: clock, hideOverlap: true },
  };
  const tooltip = Object.assign({}, AXIS.tooltip, {
    formatter: items => `${clock(items[0].value[0])}<br>${items.filter(p => p.value[1] !== null).map(p => `${p.marker}${esc(p.seriesName)} ${short(p.value[1])}`).join('<br>')}`,
  });
  const dashed = (c, w) => ({ lineStyle: { width: w || 1.2, type: 'dashed', color: c }, itemStyle: { color: c } });
  const many = u.members.length > 1;
  const per = key => {
    const lines = u.members.map((m, k) => line(m.name, perMinute(s, p => p.m[k][key]), memberColor(k)));
    if (many)
      lines.push(line('합계', perMinute(s, p => sum(p.m, x => x[key])), '#e6edf3', dashed('#e6edf3', 1.4)));
    return lines;
  };
  const healers = u.members.map((m, k) => k).filter(k => s.length && s[s.length - 1].m[k].c > 0);
  const sets = [
    per('k'), per('e'), per('s'),
    u.members.map((m, k) => line(`${m.name} 받음`, perMinute(s, p => p.m[k].h), memberColor(k)))
      .concat(healers.map(k => line(`${u.members[k].name} 시전`, perMinute(s, p => p.m[k].c), memberColor(k), dashed(memberColor(k))))),
    per('d'),
    [line('필살기 시전 체력', windowed(s, p => sum(p.m, x => x.a), p => sum(p.m, x => x.s)), '#f85149'),
      line('체력 최저', s.map(p => [p.t, Math.min(...p.m.map(x => x.l))]), '#d29922', dashed('#d29922'))],
  ];
  const values = sets.map(lines => lines.map(l => latest(l.data)));
  ['b1', 'b2', 'b3', 'b4', 'b5', 'b6'].forEach((id, i) => {
    const target = chart(id);
    if (!target)
      return;
    const labels = Object.assign({}, AXIS.yAxis.axisLabel, i === 5 ? { formatter: '{value}%' } : { formatter: short });
    const yAxis = Object.assign({}, AXIS.yAxis, i === 5 ? { min: 0, max: 100 } : {}, { axisLabel: labels });
    target.setOption(Object.assign({}, AXIS, { legend: { show: false }, grid: { left: 52, right: 14, top: 14, bottom: 20 }, tooltip, xAxis, yAxis, series: sets[i] }), true);
  });
  const total = i => values[i][many ? values[i].length - 1 : 0];
  $('b1-v').textContent = short(total(0));
  $('b2-v').textContent = short(total(1));
  $('b3-v').textContent = short(total(2));
  const got = sum(values[3].slice(0, u.members.length), v => v || 0), gave = sum(values[3].slice(u.members.length), v => v || 0);
  $('b4-v').textContent = gave > 0 ? `${short(got)} · ${Math.round(got / gave * 100)}%` : short(got);
  $('b5-v').textContent = short(total(4));
  const struck = values[5][0], low = values[5][1];
  $('b6-v').textContent = `${struck !== null ? `${Math.round(struck)}%` : '-'} · ${low !== null ? `${Math.round(low)}%` : '-'}`;
}

function renderBand(u) {
  const end = Math.max(1, u.watched / 1000);
  const width = (a, b) => `${Math.max(0, (Math.min(b, end) - Math.max(a, 0)) / end * 100)}%`;
  const share = {};
  const rows = u.members.map((m, k) => {
    const parts = arr(arr(u.band)[k]);
    parts.forEach(p => share[p.w] = (share[p.w] || 0) + Math.max(0, Math.min(p.to, end) - p.from));
    const strip = parts.map(p => {
      const doing = DOING[p.w] || DOING.wait;
      return `<i style="width:${width(p.from, p.to)};background:${doing[1]}" title="${doing[0]}${p.task ? ` · ${esc(p.task)}` : ''} ${clock(p.from)}~${clock(p.to)}"></i>`;
    }).join('');
    return `<div class="row"><span>${esc(m.name)}</span><div class="strip">${strip}</div></div>`;
  }).join('');
  const all = Object.values(share).reduce((t, v) => t + v, 0) || 1;
  const head = Object.entries(share).sort((a, b) => b[1] - a[1]).slice(0, 4).map(([w, v]) => `${(DOING[w] || DOING.wait)[0]} ${Math.round(v / all * 100)}%`).join(' · ');
  const maps = arr(u.maps).map(p => `<span style="width:${width(p.from, p.to)}" title="${esc(p.w)} ${clock(p.from)}~${clock(p.to)}">${esc(p.w)}</span>`).join('');
  const keys = Object.values(DOING).map(([w, c]) => `<span><i style="background:${c}"></i>${w}</span>`).join('');
  const html = `<h3>하는 일 · 사냥터 흐름<b>${head || '-'}</b></h3>${rows}<div class="maps"><span style="border:0;padding:0">사냥터</span><div>${maps}</div></div><div class="keys">${keys}</div>`;
  if ($('i-unit-band').innerHTML !== html)
    $('i-unit-band').innerHTML = html;
}

function chart(id) {
  if (!window.echarts)
    return null;
  if (!S.charts[id])
    S.charts[id] = echarts.init($(id));
  return S.charts[id];
}

const AXIS = {
  animation: true,
  animationDuration: 600,
  animationDurationUpdate: TWEEN_MS,
  animationEasingUpdate: 'linear',
  grid: { left: 48, right: 40, top: 22, bottom: 20 },
  tooltip: {
    trigger: 'axis', backgroundColor: '#161b22', borderColor: '#30363d', textStyle: { color: '#e6edf3', fontSize: 13 },
    formatter: items => `${clock(items[0].value[0])}<br>${items.map(p => `${p.marker}${esc(p.seriesName)} ${num(p.value[1])}`).join('<br>')}`,
  },
  legend: { top: 0, right: 0, icon: 'rect', itemWidth: 10, itemHeight: 2, textStyle: { color: '#8d96a0', fontSize: 12 } },
  yAxis: { type: 'value', splitLine: { lineStyle: { color: '#21262d' } }, axisLabel: { color: '#6e7681', fontSize: 11 } },
};
const line = (name, data, color, extra) => Object.assign({ name, type: 'line', data, showSymbol: false, smooth: 0.3, lineStyle: { width: 1.4, color }, itemStyle: { color } }, extra || {});

function draw(prefix, timeline, ids) {
  const xAxis = {
    type: 'value', min: 'dataMin', max: 'dataMax', splitLine: { show: false }, axisLine: { lineStyle: { color: '#30363d' } }, axisTick: { show: false },
    axisLabel: { color: '#6e7681', fontSize: 11, formatter: clock, hideOverlap: true },
  };
  const perMinute = key => timeline.map((p, i) => {
    const back = timeline[Math.max(0, i - 15)];
    const span = p.t - back.t;
    return span > 0 ? Math.round((p[key] - back[key]) / span * 60) : 0;
  });
  const xy = values => values.map((v, i) => [timeline[i].t, v]);
  const field = key => timeline.map(p => [p.t, p[key]]);
  const sets = [
    [line('초당 요청', field('rps'), '#4493f8', { areaStyle: { color: 'rgba(56,139,253,0.08)' } }), line('초당 실패', field('fps'), '#f85149')],
    [line('p50', field('p50'), '#6e7681'), line('p95', field('p95'), '#4493f8'), line('p99', field('p99'), '#8d96a0', { lineStyle: { width: 1, type: 'dashed', color: '#8d96a0' } })],
    [line('접속 봇', field('bots'), '#4493f8', { areaStyle: { color: 'rgba(56,139,253,0.08)' } }), line('Agent', field('agents'), '#8d96a0', { yAxisIndex: 1, step: 'end', smooth: false })],
    [line('처치', xy(perMinute('kills')), '#4493f8'), line('사망', xy(perMinute('deaths')), '#8d96a0')],
  ];
  ids.forEach((id, i) => {
    const target = chart(id);
    if (!target)
      return;
    const yAxis = i === 2 ? [AXIS.yAxis, Object.assign({}, AXIS.yAxis, { splitLine: { show: false }, minInterval: 1 })] : AXIS.yAxis;
    target.setOption(Object.assign({}, AXIS, { xAxis, yAxis, series: sets[i] }));
  });
  return { perMinute };
}

function renderLoad() {
  const state = S.state;
  const agents = state.agents;
  const run = state.run && state.run.kind === 'load' ? state.run : null;
  const active = !!state.run && state.run.state !== 'done';
  const live = agents.filter(a => a.state !== 'lost');
  const timeline = run ? run.timeline : [];
  const last = timeline[timeline.length - 1] || {};

  count('l-agents', [live.length], whole);
  $('l-fleet').innerHTML = fleetSummary(agents);
  $('l-tab-agents').textContent = agents.length;
  const bots = agents.reduce((t, a) => t + a.bots, 0);
  count('l-bots', [bots, run ? run.users : 0], pair);
  $('l-meter').style.width = run && run.users ? `${Math.min(100, bots / run.users * 100)}%` : '0%';
  const working = agents.filter(a => a.state === 'run');
  $('l-bots-sub').textContent = working.length ? `Agent당 평균 ${num(Math.round(bots / working.length))} · 최소 ${num(Math.min(...working.map(a => a.bots)))} · 최대 ${num(Math.max(...working.map(a => a.bots)))}` : '-';
  count('l-rps', [last.rps || 0], whole);
  $('l-rps-sub').textContent = timeline.length ? `최근 최고 ${num(Math.max(...timeline.map(p => p.rps)))}` : '-';
  const packets = run ? run.stats.filter(r => kind(r.name) === 'packet') : [];
  const total = packets.reduce((t, r) => t + r.count, 0), fails = packets.reduce((t, r) => t + r.failures, 0);
  count('l-fail', [total ? fails / total * 100 : 0], v => `${v[0].toFixed(2)}%`);
  $('l-fail-sub').textContent = `초당 실패 ${num(last.fps)} · 누적 ${num(fails)}`;
  count('l-p95', [last.p95], v => `${num(Math.round(v[0]))} ms`);
  $('l-p95-sub').textContent = last.p50 !== undefined ? `p50 ${num(last.p50)} · p99 ${num(last.p99)}` : '-';

  if (S.view === 'load') {
    const { perMinute } = draw('l', timeline, ['c1', 'c2', 'c3', 'c4']);
    const kills = perMinute('kills'), deaths = perMinute('deaths');
    count('l-kills', [kills[kills.length - 1] || 0, deaths[deaths.length - 1] || 0], pair);
    const exp = perMinute('exp');
    $('l-kills-sub').textContent = `분당 경험치 ${num(exp[exp.length - 1])}`;
    count('c1-v', [last.rps || 0], whole);
    count('c2-v', [last.p95], v => `${num(Math.round(v[0]))} ms`);
    count('c3-v', [last.bots || 0], whole);
    count('c4-v', [kills[kills.length - 1] || 0], whole);
  }

  const rows = run ? run.stats.slice().sort((a, b) => b.count - a.count) : [];
  $('l-tab-requests').textContent = rows.length || '';
  $('l-stats').innerHTML = statsRows(rows.map(r => {
    const timed = r.timed > 0;
    return `<tr><td class="mono">${esc(r.name)}</td><td><span class="tag">${kind(r.name)}</span></td><td class="num">${num(r.count)}</td><td class="num${r.failures ? ' bad' : ''}">${num(r.failures)}</td>
<td class="num">${timed ? num(r.p50) : '-'}</td><td class="num">${timed ? num(r.p95) : '-'}</td><td class="num">${timed ? num(r.p99) : '-'}</td><td class="num">${r.rps}</td></tr>`;
  }).join(''), 8);

  const errors = rows.filter(r => r.failures > 0).sort((a, b) => b.failures - a.failures);
  $('l-tab-errors').textContent = errors.length || '';
  $('l-grp-perf').textContent = errors.length || '';
  S.hunters = run && run.hunters ? run.hunters : [];
  renderHunt();
  renderHosts(run && run.hosts ? run.hosts : {});
  $('l-errors').innerHTML = statsRows(errors.map(r => `<tr><td class="mono">${esc(r.name)}</td><td class="num bad">${num(r.failures)}</td><td class="num">${num(r.count)}</td><td class="num">${(r.failures / r.count * 100).toFixed(1)}%</td></tr>`).join(''), 4);

  const goals = run ? Object.entries(run.goals).sort((a, b) => b[1] - a[1]) : [];
  const peak = Math.max(1, ...goals.map(g => g[1]));
  if (goals.length) {
    sync($('l-goals'), goals, g => g[0], ([name]) => {
      const row = document.createElement('div');
      row.innerHTML = `<span>${esc(name)}</span><span><b></b></span><span class="num"></span>`;
      return row;
    }, (row, [, value]) => {
      row.querySelector('b').style.width = `${value / peak * 100}%`;
      row.lastElementChild.textContent = num(value);
    });
  } else {
    $('l-goals').innerHTML = '<div class="empty">아직 기록이 없습니다</div>';
  }

  const levels = run && run.levels ? Object.entries(run.levels).sort((a, b) => Number(a[0]) - Number(b[0])) : [];
  const tallest = Math.max(1, ...levels.map(l => l[1]));
  if (levels.length) {
    sync($('l-levels'), levels, l => l[0], () => {
      const row = document.createElement('div');
      row.innerHTML = '<span></span><span><b></b></span><span class="num"></span>';
      return row;
    }, (row, [band, value]) => {
      row.firstElementChild.textContent = `Lv ${band}~${Number(band) + 9}`;
      row.querySelector('b').style.width = `${value / tallest * 100}%`;
      row.lastElementChild.textContent = num(value);
    });
  } else {
    $('l-levels').innerHTML = '<div class="empty">아직 기록이 없습니다</div>';
  }

  const counts = working.map(a => a.bots);
  if (counts.length) {
    const low = Math.min(...counts), high = Math.max(...counts), width = Math.max(1, Math.ceil((high - low + 1) / 12));
    const buckets = Array.from({ length: Math.ceil((high - low + 1) / width) }, () => 0);
    counts.forEach(c => buckets[Math.floor((c - low) / width)]++);
    const top = Math.max(...buckets);
    sync($('l-dist'), buckets, (v, i) => i, () => document.createElement('i'), (bar, v, i) => {
      bar.style.height = `${Math.max(4, Math.round(v / top * 100))}%`;
      bar.title = `${low + i * width}~${low + (i + 1) * width - 1}봇 · ${v}대`;
    });
    $('l-dist-axis').innerHTML = `<span>${num(low)}봇</span><span>${num(high)}봇</span>`;
  } else {
    sync($('l-dist'), [], (v, i) => i, null, null);
    $('l-dist-axis').innerHTML = '<span>실행 중인 Agent가 없습니다</span>';
  }
  S.fleets.la(agents);

  const running = run && run.state === 'running';
  if (run && S.loadRun !== run.id) {
    S.loadRun = run.id;
    $('l-users').value = run.users;
    $('l-rate').value = run.rate;
    $('l-cap').value = run.cap;
    $('l-duration').value = run.duration;
    $('l-offset').value = run.offset;
    $('l-client').value = run.client;
    $('l-target').value = run.target || '';
  }
  ['l-rate', 'l-cap', 'l-duration', 'l-offset', 'l-client', 'l-target'].forEach(id => $(id).disabled = !!running);
  $('l-start').textContent = running ? '봇 수 적용' : '시작';
  $('l-start').disabled = active && !running;
  $('l-stop').disabled = !running;
}

function tick() {
  const c = S.clock;
  const run = S.state && S.state.run;
  const elapsed = c.live ? Math.min(c.base + (performance.now() - c.at) / 1000, c.base + 3) : c.base;
  c.shown = c.live ? Math.max(c.shown, elapsed) : elapsed;
  const integration = run && run.kind === 'integration', load = run && run.kind === 'load';
  $('i-elapsed').textContent = integration ? clock(c.shown) : '-';
  $('i-status').textContent = integration ? `${run.state.toUpperCase()} · ${clock(c.shown)}` : 'IDLE';
  $('l-status').firstChild.textContent = load ? `${run.state.toUpperCase()} · ${clock(c.shown)}${c.duration ? ' / ' + clock(c.duration * 60) : ''}` : 'IDLE';
  $('l-time').style.width = load && c.duration ? `${Math.min(100, c.shown / (c.duration * 60) * 100)}%` : '0%';
}

function render() {
  if (!S.state)
    return;
  const run = S.state.run;
  const c = S.clock;
  if (run) {
    if (c.id !== run.id)
      c.shown = 0;
    Object.assign(c, { id: run.id, base: run.elapsed, at: performance.now(), live: run.state !== 'done', duration: run.duration || 0 });
  } else {
    Object.assign(c, { id: null, base: 0, shown: 0, live: false, duration: 0 });
  }
  renderIntegration();
  renderLoad();
  tick();
}

async function loadCatalog() {
  try {
    S.catalog = await api('/api/suites');
    renderCatalog();
  } catch (error) {
    notice('i-notice', `스위트 목록을 읽지 못했습니다: ${error.message}`, true);
  }
}

async function loadTargets() {
  try {
    const { targets } = await api('/api/targets');
    document.querySelectorAll('[data-targets]').forEach(select => {
      const chosen = select.value;
      select.innerHTML = '<option value="">config 기본</option>' + targets.map(t =>
        `<option value="${esc(t.address)}">${esc(t.label || t.name)} · ${esc(t.address)}</option>`).join('');
      if ([...select.options].some(o => o.value === chosen))
        select.value = chosen;
    });
  } catch (error) {
    notice('l-notice', `접속 대상 목록을 읽지 못했습니다: ${error.message}`, true);
  }
}

async function reload(button) {
  button.disabled = true;
  try {
    const result = await api('/api/reload', {});
    const broken = result.files.filter(f => f.error);
    const text = `다시 읽었습니다 · 스위트 ${result.suites}개${broken.length ? ' · 오류: ' + broken.map(f => `${f.path} (${f.error})`).join(', ') : ''}`;
    notice('i-notice', text, broken.length > 0);
    notice('l-notice', text, broken.length > 0);
    await loadCatalog();
    await loadTargets();
  } catch (error) {
    notice('i-notice', error.message, true);
    notice('l-notice', error.message, true);
  }
  updateIntegrationButtons();
}

async function loadHistory() {
  try {
    const runs = await api('/api/runs');
    $('h-runs').innerHTML = runs.length ? runs.map(r => `<tr data-run="${esc(r.id)}"><td class="mono">${esc(r.id)}</td><td><span class="tag">${r.kind === 'load' ? '부하' : '통합'}</span></td>
<td>${local(r.started_at)}</td><td class="num">${clock(r.elapsed)}</td><td>${r.kind === 'load' ? `요청 ${num(r.requests)} · 실패 ${num(r.failures)}` : `<span class="good">통과 ${r.passed}</span> · <span class="${r.failed ? 'bad' : 'faint'}">실패 ${r.failed}</span>`}</td></tr>`).join('')
      : '<tr><td colspan="5" class="empty">끝난 실행이 없습니다</td></tr>';
  } catch (error) {
    $('h-runs').innerHTML = `<tr><td colspan="5" class="empty bad">${esc(error.message)}</td></tr>`;
  }
}

async function showRun(id) {
  $('h-runs').querySelectorAll('tr').forEach(r => r.classList.toggle('on', r.dataset.run === id));
  const run = await api(`/api/runs/${encodeURIComponent(id)}`);
  $('h-detail').hidden = false;
  $('h-title').textContent = run.id;
  $('h-sub').textContent = `${local(run.started_at)} ~ ${local(run.finished_at)} · ${clock(run.elapsed)}${run.kind === 'load' ? ` · 봇 ${num(run.users)}` : ''}`;
  $('h-files').innerHTML = ['summary.json', 'timeline.jsonl', 'stats.csv'].map(f => `<a href="/api/runs/${encodeURIComponent(run.id)}/${f}">${f}</a>`).join('');
  $('h-suites-wrap').hidden = !run.suites.length;
  $('h-suites').innerHTML = run.suites.map(s => `<tr><td class="file">${esc(s.name)}${s.progress && s.progress.jobs ? `<div class="desc">${laneProgress(s.progress)}</div>` : ''}</td><td class="${SUITE_CLS[s.state]}">${SUITE_WORD[s.state] || s.state}</td><td class="mono">${esc(s.agent_name || '-')}</td><td class="num">${s.attempts}</td><td class="num">${s.seconds ? s.seconds + '초' : '-'}</td></tr>`).join('');
  $('h-stats').innerHTML = statsRows(run.stats.map(r => `<tr><td class="mono">${esc(r.name)}</td><td class="num">${num(r.count)}</td><td class="num${r.failures ? ' bad' : ''}">${num(r.failures)}</td>
<td class="num">${r.timed ? num(r.p50) : '-'}</td><td class="num">${r.timed ? num(r.p95) : '-'}</td><td class="num">${r.timed ? num(r.p99) : '-'}</td><td class="num">${r.rps}</td></tr>`).join(''), 7);
  draw('h', run.timeline || [], ['h1', 'h2']);
  const from = scrollY;
  const to = Math.min($('h-detail').getBoundingClientRect().top + scrollY - 16, document.documentElement.scrollHeight - innerHeight);
  const start = performance.now();
  const step = now => {
    const p = Math.min(1, (now - start) / 450);
    scrollTo(0, from + (to - from) * (1 - (1 - p) ** 3));
    if (p < 1)
      requestAnimationFrame(step);
  };
  requestAnimationFrame(step);
}

function show(view) {
  S.view = view;
  document.querySelectorAll('.view').forEach(v => v.hidden = v.id !== view);
  document.querySelectorAll('.views a').forEach(a => a.classList.toggle('on', a.dataset.view === view));
  store.set('fb.cluster.view', view);
  if (view === 'history')
    loadHistory();
  render();
  Object.values(S.charts).forEach(c => c.resize());
}

function connect() {
  const socket = new WebSocket(`${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/ws/dashboard`);
  socket.onopen = () => {
    $('online').textContent = 'Master 온라인';
    $('online').classList.remove('off');
  };
  socket.onmessage = event => {
    const message = JSON.parse(event.data);
    if (message.type !== 'state')
      return;
    S.state = message;
    render();
  };
  socket.onclose = () => {
    $('online').textContent = 'Master 연결 끊김';
    $('online').classList.add('off');
    setTimeout(connect, 2000);
  };
}

function tagged(bot) {
  return `${esc(bot.name)} <span class="tag">${esc(bot.class || '평민')} ${bot.level}</span>`;
}

function renderHunt() {
  const f = S.hunt;
  const query = f.query.trim();
  const crew = h => `${h.master} ${h.ground}`;
  const sizes = {};
  S.hunters.forEach(h => { if (h.master) sizes[crew(h)] = (sizes[crew(h)] || 0) + 1; });
  const all = S.hunters.map(h => h.master && sizes[crew(h)] < 2 ? { ...h, master: '' } : h);
  const shown = all.filter(h => (f.classes.has(h.class) || !CLASSES.includes(h.class)) && h.level >= f.min && h.level <= f.max &&
    (!query || h.name.includes(query) || h.ground.includes(query)));
  const visible = {};
  shown.forEach(h => { if (h.master) visible[crew(h)] = (visible[crew(h)] || 0) + 1; });
  const list = shown.map(h => h.master && visible[crew(h)] < 2 ? { ...h, master: '' } : h)
    .filter(h => f.kind === 'all' || (f.kind === 'group') === !!h.master);
  const masters = new Set(all.filter(h => h.master).map(h => h.master));
  const grouped = all.filter(h => h.master).length;
  $('l-tab-hunt').textContent = all.length || '';
  $('l-grp-bots').textContent = all.length || '';
  $('l-hunt-kinds').innerHTML = [['all', '전체'], ['group', '그룹'], ['solo', '솔로']]
    .map(([k, label]) => `<button class="lbl${f.kind === k ? ' on' : ''}" data-kind="${k}">${label}</button>`).join('');
  $('l-hunt-sum').textContent = `사냥 중 ${num(all.length)} · 그룹 ${num(masters.size)}개 (${num(grouped)}명) · 솔로 ${num(all.length - grouped)} · 사냥터 ${num(new Set(all.map(h => h.ground)).size)}곳`;
  $('l-hunt-classes').innerHTML = CLASSES.map(c => `<button class="lbl${f.classes.has(c) ? ' on' : ''}" data-class="${esc(c)}">${esc(c)}</button>`).join('');

  const grounds = new Map();
  list.forEach(h => {
    if (!grounds.has(h.ground))
      grounds.set(h.ground, []);
    grounds.get(h.ground).push(h);
  });
  if (!grounds.size) {
    $('l-hunt').innerHTML = `<tr><td colspan="6"><div class="empty">${all.length ? '조건에 맞는 봇이 없습니다' : '지금 사냥터에서 사냥 중인 봇이 없습니다'}</div></td></tr>`;
    return;
  }

  $('l-hunt').innerHTML = [...grounds.entries()].sort((a, b) => b[1].length - a[1].length).map(([ground, bots]) => {
    const levels = bots.map(b => b.level);
    const crews = new Map();
    const solos = [];
    bots.forEach(b => {
      if (b.master) {
        if (!crews.has(b.master))
          crews.set(b.master, []);
        crews.get(b.master).push(b);
      } else {
        solos.push(b);
      }
    });
    const mix = CLASSES.map(c => [c, bots.filter(b => b.class === c).length]).filter(([, n]) => n).map(([c, n]) => `${c} ${n}`).join(' · ');
    const open = f.open.has(ground);
    const row = `<tr class="ground${open ? ' on' : ''}" data-ground="${esc(ground)}"><td>${esc(ground)}</td><td class="num">${num(bots.length)}</td>
<td class="mono">${Math.min(...levels)}–${Math.max(...levels)}</td><td class="num">${crews.size}</td><td class="num">${solos.length}</td><td class="roles">${esc(mix)}</td></tr>`;
    if (!open)
      return row;

    const lines = [...crews.entries()].sort((a, b) => b[1].length - a[1].length).map(([master, members]) => {
      members.sort((a, b) => (b.name === master) - (a.name === master) || b.level - a.level);
      const strikers = members.filter(m => m.class === '전사' || m.class === '도적').length;
      const poets = members.filter(m => m.class === '도사').length;
      const mages = members.filter(m => m.class === '주술사').length;
      return `<div class="crew"><b>그룹 ${members.length}명 · 격수 ${strikers} : 도사 ${poets}${mages ? ` · 주술사 ${mages}` : ''}</b>
${members.map(m => `<span>${tagged(m)}${m.name === master ? '<em>그룹장</em>' : ''}</span>`).join('')}</div>`;
    });
    if (solos.length) {
      const shown = (f.more.has(ground) ? solos : solos.slice(0, 12)).sort((a, b) => b.level - a.level);
      const rest = solos.length - shown.length;
      lines.push(`<div class="crew"><b>솔로 ${solos.length}명</b>${shown.map(b => `<span>${tagged(b)}</span>`).join('')}${rest > 0 ? `<button class="more" data-more="${esc(ground)}">${rest}명 더 보기</button>` : ''}</div>`);
    }
    return `${row}<tr class="detail"><td colspan="6">${lines.join('')}</td></tr>`;
  }).join('');
}

function renderHosts(hosts) {
  const rows = Object.entries(hosts).filter(([id]) => Number(id) >= 0).sort((a, b) => b[1] - a[1] || Number(a[0]) - Number(b[0]));
  const live = rows.filter(r => r[1] > 0).length;
  $('l-tab-hosts').textContent = rows.length ? `${live}/${rows.length}` : '';
  $('l-grp-infra').textContent = rows.length ? `${live}/${rows.length}` : '';
  if (!rows.length) {
    $('l-hosts').innerHTML = '<div class="empty">아직 기록이 없습니다</div>';
    return;
  }
  const peak = Math.max(1, ...rows.map(r => r[1]));
  $('l-hosts').innerHTML = rows.map(([id, count]) => {
    const grounds = {};
    S.hunters.filter(h => String(h.server) === id).forEach(h => grounds[h.ground] = (grounds[h.ground] || 0) + 1);
    const ranked = Object.entries(grounds).sort((a, b) => b[1] - a[1]);
    const tip = ranked.slice(0, 10).map(([g, n]) => `${g} ${n}명`).join('\n') || '사냥 중인 봇 없음';
    const top = ranked.slice(0, 2).map(([g]) => g).join(', ');
    return `<div title="${esc(tip)}"><span>game-world-1-${esc(id)}<small>${esc(top || (count ? '' : '접속 없음'))}</small></span><span><b style="width:${count / peak * 100}%"></b></span><span class="num">${num(count)}</span></div>`;
  }).join('');
}

function bind() {
  document.querySelectorAll('[data-tabs]').forEach(bar => {
    const group = bar.dataset.tabs;
    bar.addEventListener('click', e => {
      const button = e.target.closest('[data-tab]');
      if (!button)
        return;
      bar.querySelectorAll('[data-tab]').forEach(x => x.setAttribute('aria-selected', String(x === button)));
      document.querySelectorAll(`[data-panel^="${group}:"]`).forEach(p => p.hidden = p.dataset.panel !== `${group}:${button.dataset.tab}`);
      Object.values(S.charts).forEach(c => c.resize());
      if ((group === 'itab' || group === 'ibot') && S.state)
        renderIntegration();
    });
  });
  document.querySelectorAll('[data-fleet]').forEach(host => S.fleets[host.dataset.fleet] = fleet(host, host.dataset.mode));
  $('l-hunt').addEventListener('click', e => {
    const head = e.target.closest('[data-ground]');
    const more = e.target.closest('[data-more]');
    if (head) {
      const g = head.dataset.ground;
      if (S.hunt.open.has(g))
        S.hunt.open.delete(g);
      else
        S.hunt.open.add(g);
    } else if (more) {
      S.hunt.more.add(more.dataset.more);
    } else {
      return;
    }
    renderHunt();
  });
  $('l-hunt-classes').addEventListener('click', e => {
    const button = e.target.closest('[data-class]');
    if (!button)
      return;
    const c = button.dataset.class;
    if (S.hunt.classes.has(c))
      S.hunt.classes.delete(c);
    else
      S.hunt.classes.add(c);
    renderHunt();
  });
  $('l-hunt-kinds').addEventListener('click', e => {
    const button = e.target.closest('[data-kind]');
    if (!button)
      return;
    S.hunt.kind = button.dataset.kind;
    renderHunt();
  });
  $('i-units').addEventListener('click', e => {
    const button = e.target.closest('[data-unit]');
    if (!button || button.dataset.unit === S.bots.unit)
      return;
    S.bots.unit = button.dataset.unit;
    S.bots.member = 0;
    renderIntegration();
  });
  $('i-unit-pick').addEventListener('click', e => {
    const button = e.target.closest('[data-member]');
    if (!button)
      return;
    S.bots.member = Number(button.dataset.member);
    renderIntegration();
  });
  $('l-hunt-search').addEventListener('input', e => { S.hunt.query = e.target.value; renderHunt(); });
  $('l-hunt-min').addEventListener('input', e => { S.hunt.min = Number(e.target.value) || 0; renderHunt(); });
  $('l-hunt-max').addEventListener('input', e => { S.hunt.max = e.target.value === '' ? 99 : Number(e.target.value); renderHunt(); });
  document.querySelectorAll('.views a').forEach(a => a.addEventListener('click', () => show(a.dataset.view)));

  const toggle = (names, on) => {
    names.forEach(n => on ? S.selected.add(n) : S.selected.delete(n));
    store.set('fb.cluster.selected', [...S.selected]);
    renderCatalog();
  };
  $('i-suites').addEventListener('click', e => {
    const row = e.target.closest('[data-suite]');
    if (row)
      toggle([row.dataset.suite], !S.selected.has(row.dataset.suite));
  });
  $('i-labels').addEventListener('click', e => {
    const button = e.target.closest('[data-label]');
    if (!button || !S.catalog)
      return;
    const label = button.dataset.label;
    const names = S.catalog.suites.filter(s => s.labels.includes(label) || (label === 'serial' && s.serial)).map(s => s.name);
    toggle(names, !names.every(n => S.selected.has(n)));
  });
  $('i-all').addEventListener('click', () => S.catalog && toggle(S.catalog.suites.map(s => s.name), true));
  $('i-none').addEventListener('click', () => S.catalog && toggle([...S.selected], false));
  $('i-failed').addEventListener('click', () => {
    const run = S.state && S.state.run;
    if (!run || run.kind !== 'integration')
      return;
    S.selected = new Set(run.suites.filter(s => s.state === 'failed' || s.state === 'lost').map(s => s.name));
    store.set('fb.cluster.selected', [...S.selected]);
    renderCatalog();
  });
  $('i-search').addEventListener('input', e => { S.search = e.target.value; renderCatalog(); });

  $('i-start').addEventListener('click', async () => {
    $('i-start').disabled = true;
    try {
      const order = S.catalog.suites.map(s => s.name).filter(n => S.selected.has(n));
      await api('/api/runs', { kind: 'integration', suites: order, client: $('i-client').value, target: $('i-target').value, retry: Number($('i-retry').value) });
      notice('i-notice', '');
      document.querySelector('[data-tabs="itab"] [data-tab="plan"]').click();
    } catch (error) {
      notice('i-notice', error.message, true);
    }
    updateIntegrationButtons();
  });
  $('i-stop').addEventListener('click', () => api('/api/runs/current/stop', {}).catch(error => notice('i-notice', error.message, true)));
  $('i-hook-stop').addEventListener('click', () => api('/api/runs/current/stop', {}).catch(error => notice('i-notice', error.message, true)));
  $('i-hook-list').addEventListener('click', event => {
    const row = event.target.closest('tr[data-hook]');
    if (row) {
      S.hooks.picked = Number(row.dataset.hook);
      drawHooks();
    }
  });
  $('l-start').addEventListener('click', async () => {
    const run = S.state && S.state.run;
    try {
      if (run && run.kind === 'load' && run.state === 'running') {
        await api('/api/runs/current/scale', { users: Number($('l-users').value) });
      } else {
        await api('/api/runs', {
          kind: 'load', users: Number($('l-users').value), rate: Number($('l-rate').value), cap: Number($('l-cap').value),
          duration: Number($('l-duration').value), offset: Number($('l-offset').value), client: $('l-client').value,
          target: $('l-target').value,
        });
      }
      notice('l-notice', '');
    } catch (error) {
      notice('l-notice', error.message, true);
    }
  });
  $('l-stop').addEventListener('click', () => api('/api/runs/current/stop', {}).catch(error => notice('l-notice', error.message, true)));
  $('i-reload').addEventListener('click', () => reload($('i-reload')));
  $('l-reload').addEventListener('click', () => reload($('l-reload')));
  $('h-runs').addEventListener('click', e => {
    const row = e.target.closest('[data-run]');
    if (row)
      showRun(row.dataset.run).catch(error => alert(error.message));
  });
  window.addEventListener('resize', () => Object.values(S.charts).forEach(c => c.resize()));
}

bind();
setInterval(tick, 250);
show(['integration', 'load', 'scenes', 'history'].includes(location.hash.slice(1)) ? location.hash.slice(1) : store.get('fb.cluster.view', 'integration'));
loadCatalog();
loadTargets();
connect();
