'use strict';

const O = { url: 'http://127.0.0.1:8092', catalog: null, state: null, refused: '', search: '', selected: new Set(store.get('fb.scenes.selected', [])), skip: new Set(store.get('fb.scenes.skip', [])) };
const O_RUN = { building: '준비 중', running: '실행 중', done: '끝남', stopped: '중지', failed: '실패' };
const O_ROW = { waiting: ['실행 중', 'run'], passed: ['통과', 'good'], failed: ['실패', 'bad'] };
const O_MACHINE = { idle: ['대기', 'faint'], busy: ['실행 중', 'run'], stale: ['재배포 필요', 'warn'], fault: ['오류', 'bad'], lost: ['끊김', 'bad'] };
const O_CHECK = { kills: '처치', hits: '맞은 횟수', deaths: '사망' };
const oLive = () => !!(O.state && O.state.run && ['building', 'running'].includes(O.state.run.state));
const oFixed = value => value === null || value === undefined ? '-' : Number(value).toFixed(2);

function oPick(names, on) {
  names.forEach(name => on ? O.selected.add(name) : O.selected.delete(name));
  store.set('fb.scenes.selected', [...O.selected]);
  oCatalog();
}

function oCatalog() {
  if (!O.catalog)
    return;
  const scenes = O.catalog.scenes;
  const files = {};
  scenes.forEach(scene => (files[scene.file] = files[scene.file] || []).push(scene.title));
  $('o-files').innerHTML = Object.entries(files).map(([file, names]) => {
    const count = names.filter(name => O.selected.has(name)).length;
    const mark = count === 0 ? '' : count === names.length ? 'on' : 'some';
    return `<button class="lbl${mark ? ' on' : ''}" data-file="${esc(file)}"><span class="box ${mark}"></span>${esc(file)}<em>${names.length}</em></button>`;
  }).join('');
  $('o-scenes').innerHTML = scenes.filter(scene => scene.title.includes(O.search)).map(scene =>
    `<tr class="pick" data-scene="${esc(scene.title)}"><td><span class="box${O.selected.has(scene.title) ? ' on' : ''}"></span></td><td class="file">${esc(scene.title)}</td><td class="num">${scene.seeds}</td><td class="num">${clock(scene.span)}</td></tr>`).join('');
  $('o-tab-pick').textContent = O.selected.size || '';
  oButtons();
}

function oButtons() {
  $('o-start').disabled = !O.state || oLive() || !O.selected.size;
  $('o-stop').disabled = !oLive();
  $('o-failed').disabled = !(O.state && O.state.run && O.state.run.rows.some(row => row.state === 'failed'));
}

function oCell(metric, compared) {
  if (!compared || metric.now === null || metric.base === null)
    return `<td class="num cell">${oFixed(metric.now)}</td>`;
  const sign = metric.change > 0 ? '+' : '';
  const change = `(${sign}${oFixed(metric.change)} ± ${oFixed(metric.error)})`;
  return `<td class="num cell">${oFixed(metric.base)} → ${oFixed(metric.now)}<div class="${metric.clear ? '' : 'faint'}">${metric.clear ? `<b>${change}</b>` : change}</div></td>`;
}

function oRows(run) {
  const compared = !!run.options.base;
  const cells = metrics => Object.keys(O_CHECK).map(name => oCell(metrics[name], compared)).join('');
  const rows = run.rows.map(row => {
    const [word, cls] = row.state === 'waiting' && !oLive() ? ['미완료', 'faint'] : O_ROW[row.state];
    const total = row.seeds * (compared ? 2 : 1);
    const played = row.now + (row.base || 0);
    const missed = row.checks.filter(check => !check.ok).map(check =>
      `<div class="desc">${check.goal ? '목표 미달' : '기준 미달'} · ${esc(check.path)} ${esc(check.sign)} ${check.bound}, 실제 ${oFixed(check.value)}${check.base === false ? ' · 이전 커밋도 미달' : ''}</div>`);
    const broken = row.broken.map(each => `<div class="desc bad">${each.side === 'base' ? '이전' : '지금'} 씨앗 ${each.seed} · ${esc(each.why)}</div>`);
    return `<tr><td class="file">${esc(row.title)}${missed.join('')}${broken.join('')}</td><td class="${cls}">${word}${played < total ? ` ${played}/${total}` : ''}</td>${cells(row.metrics)}</tr>`;
  });
  if (run.totals && run.rows.length > 1)
    rows.unshift(`<tr><td class="file">전체 합계</td><td></td>${cells(run.totals)}</tr>`);
  $('o-rows').innerHTML = rows.join('');
}

function oRender() {
  const { run, machines, stuck } = O.state;
  $('o-status').textContent = run ? O_RUN[run.state] : 'IDLE';
  $('o-slots').textContent = `동시 ${num(machines.filter(machine => machine.state !== 'lost' && machine.state !== 'stale' && !O.skip.has(machine.name)).reduce((sum, machine) => sum + machine.slots, 0))}개`;
  $('o-machines').innerHTML = machines.map(machine => {
    const [word, cls] = O_MACHINE[machine.state];
    const about = machine.fault || (machine.state === 'stale' ? '봇 C++가 이 코드와 달라 측정 이미지를 다시 배포해야 합니다' : `동시 ${machine.slots}개 · 도는 중 ${machine.held} · 끝냄 ${num(machine.played)}`);
    return `<button data-machine="${esc(machine.name)}"${oLive() ? ' disabled' : ''}><span class="box${O.skip.has(machine.name) ? '' : ' on'}"></span><span>${esc(machine.name)}</span><span class="${cls}">${word}</span><span class="desc">${esc(about)}</span></button>`;
  }).join('') || '<p class="help">연결된 머신이 없습니다</p>';
  if (run) {
    const failed = run.rows.filter(row => row.state === 'failed').length;
    $('o-progress').innerHTML = pair([run.done, run.jobs]);
    $('o-meter').style.width = `${run.jobs ? run.done / run.jobs * 100 : 0}%`;
    $('o-base').textContent = run.options.base ? `${run.options.base} 커밋과 비교` : '비교 없음';
    $('o-result').innerHTML = pair([run.rows.filter(row => row.state === 'passed').length, failed]);
    $('o-elapsed').textContent = clock(run.seconds);
    $('o-started').textContent = local(run.started * 1000);
    $('o-tab-results').textContent = run.rows.length || '';
    $('o-tab-results').className = failed ? 'bad' : '';
    oRows(run);
  }
  notice('o-notice', O.refused || (run && run.error) || (stuck ? '남은 실행을 맡을 머신이 없어 기다리고 있습니다' : ''), true);
  oButtons();
}

async function oLoad() {
  O.catalog = await api(`${O.url}/scenes`);
  const known = new Set(O.catalog.scenes.map(scene => scene.title));
  O.selected = new Set([...O.selected].filter(name => known.has(name)));
  const chosen = $('o-commit').value;
  $('o-commit').innerHTML = '<option value="">비교 안 함</option>' + O.catalog.commits.map(commit => `<option value="${esc(commit.id)}">${esc(commit.id)} ${esc(commit.subject)}</option>`).join('');
  $('o-commit').value = O.catalog.commits.some(commit => commit.id === chosen) ? chosen : '';
  oCatalog();
}

async function oTick() {
  if (!$('scenes').hidden) {
    try {
      O.state = await api(`${O.url}/state`);
      if (!O.catalog)
        await oLoad();
      oRender();
    } catch (error) {
      O.state = null;
      notice('o-notice', error instanceof TypeError ? '시험 서버가 꺼져 있습니다. tools\\start-scene-server.bat을 실행하세요' : error.message, true);
      oButtons();
    }
  }
  setTimeout(oTick, 1000);
}

const oTry = call => call().then(() => O.refused = '', error => {
  O.refused = error.message;
  notice('o-notice', O.refused, true);
});

$('o-files').addEventListener('click', event => {
  const button = event.target.closest('[data-file]');
  if (!button)
    return;
  const names = O.catalog.scenes.filter(scene => scene.file === button.dataset.file).map(scene => scene.title);
  oPick(names, !names.every(name => O.selected.has(name)));
});
$('o-scenes').addEventListener('click', event => {
  const row = event.target.closest('[data-scene]');
  if (row)
    oPick([row.dataset.scene], !O.selected.has(row.dataset.scene));
});
$('o-machines').addEventListener('click', event => {
  const button = event.target.closest('[data-machine]');
  if (!button || button.disabled)
    return;
  const name = button.dataset.machine;
  O.skip.has(name) ? O.skip.delete(name) : O.skip.add(name);
  store.set('fb.scenes.skip', [...O.skip]);
  oRender();
});
$('o-all').addEventListener('click', () => O.catalog && oPick(O.catalog.scenes.map(scene => scene.title), true));
$('o-none').addEventListener('click', () => oPick([...O.selected], false));
$('o-failed').addEventListener('click', () => {
  O.selected.clear();
  oPick(O.state.run.rows.filter(row => row.state === 'failed').map(row => row.title), true);
});
$('o-reload').addEventListener('click', () => oTry(oLoad));
$('o-search').addEventListener('input', event => { O.search = event.target.value; oCatalog(); });
$('o-start').addEventListener('click', () => oTry(async () => {
  $('o-start').disabled = true;
  await api(`${O.url}/start`, { scenes: [...O.selected], base: $('o-commit').value, seeds: Number($('o-seeds').value) || null, skip: [...O.skip] });
  document.querySelector('[data-tabs="otab"] [data-tab="results"]').click();
}));
$('o-stop').addEventListener('click', () => oTry(() => api(`${O.url}/stop`, {})));
oTick();
