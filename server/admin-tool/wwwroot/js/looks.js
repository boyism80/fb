import * as art from './client-art.js';

const SLOT_NAMES = { armor: '갑옷', weapon: '무기', shield: '방패', helmet: '투구', accessory: '장신구' };
const SLOT_LAYERS = { armor: 'b', weapon: 'w', shield: 's', helmet: 'c', accessory: '12' };
const UNNUMBERED = Number.MAX_SAFE_INTEGER;
const WALK_INTERVAL = 260;
const EFFECT_INTERVAL = 40;
const INPUT_DELAY = 120;
const SHAPES_PER_PAGE = 24;
const PAGER_BUTTONS = 5;
const SAME_LOOK_NAMES = 12;

const KINDS = {
    wear: {
        title: '장착 그림',
        description: '갑옷·무기 같은 착용 그림입니다. 고르면 오른쪽 캐릭터에 바로 입혀집니다.',
        registered: '등록된 아이템',
        numberOrder: '아이템 번호순',
        packs: ['character', 'item'],
        filters: Object.entries(SLOT_NAMES),
        rows: 5
    },
    drop: {
        title: '드롭 그림',
        description: '바닥에 떨어졌을 때와 가방에서 보이는 아이템 그림입니다.',
        registered: '등록된 아이템',
        numberOrder: '아이템 번호순',
        packs: ['item'],
        filters: [],
        rows: 8
    },
    mob: {
        title: '몹·NPC 그림',
        description: '몹과 NPC는 같은 그림 번호를 함께 씁니다.',
        registered: '등록된 몹·NPC',
        numberOrder: '몹·NPC 번호순',
        packs: ['mob', 'character'],
        filters: [['every', '전체'], ['mob', '몹'], ['npc', 'NPC']],
        rows: 5
    },
    effect: {
        title: '스킬 그림',
        description: '스킬을 쓸 때 나오는 이펙트입니다.',
        registered: '서버가 쓰는 이펙트',
        numberOrder: null,
        packs: ['effect'],
        filters: [],
        rows: 5
    }
};

const NEW_LOOK = { gender: 0, hair: 83, hairColor: 0, face: 0 };

function element(tag, className = '', text = null) {
    const created = document.createElement(tag);
    created.className = className;
    if (text != null) {
        created.textContent = text;
    }
    return created;
}

function button(text, onClick, className = '') {
    const created = element('button', className, text);
    created.type = 'button';
    created.onclick = onClick;
    return created;
}

function chips(host, options, current, choose) {
    host.replaceChildren(...options.map(([key, name]) => {
        const chip = button(name, () => choose(key));
        chip.setAttribute('aria-pressed', key === current);
        return chip;
    }));
}

function pager(host, page, count, open) {
    const jump = (text, target, label, disabled) => {
        const created = button(text, () => open(target));
        created.setAttribute('aria-label', label);
        created.disabled = disabled;
        return created;
    };
    const shown = Math.min(PAGER_BUTTONS, count);
    const first = Math.max(0, Math.min(page - Math.floor(PAGER_BUTTONS / 2), count - shown));
    const numbers = Array.from({ length: shown }, (_, i) => {
        const created = jump(first + i + 1, first + i, `${first + i + 1}쪽`, false);
        if (first + i === page) {
            created.setAttribute('aria-current', 'page');
        }
        return created;
    });
    host.replaceChildren(
        jump('«', 0, '처음 쪽', page === 0),
        jump('‹', page - 1, '이전 쪽', page === 0),
        ...numbers,
        jump('›', page + 1, '다음 쪽', page >= count - 1),
        jump('»', count - 1, '마지막 쪽', page >= count - 1),
        element('span', 'looks-meta', `${page + 1} / ${count}`));
}

const noPicture = (text = '그림 없음') => element('span', 'looks-none', text);

const number = entry => entry.id == null ? '미등록' : `번호 ${entry.id}`;

export function open(root, bridge, catalog, worn) {
    const ui = Object.fromEntries([...root.querySelectorAll('[data-ui]')].map(found => [found.dataset.ui, found]));
    const items = catalog.items.map(item => ({ ...item, slot: item.slot == null ? null : art.SLOTS[item.slot] }));
    const effects = new Map(catalog.effects.map(effect => [effect.id, effect]));
    const itemLooks = new Set(items.map(item => item.look));
    const mobLooks = new Set(catalog.mobs.map(mob => mob.look));
    const dresses = new Set(items.filter(item => item.slot).map(item => `${item.slot}:${item.dress}`));

    const state = {
        version: '550',
        kind: 'wear',
        filter: { wear: 'armor', mob: 'every' },
        page: { wear: 0, drop: 0, mob: 0, effect: 0 },
        selected: {},
        look: worn ? wornLook(worn) : { ...NEW_LOOK },
        direction: art.FRONT,
        motion: 'stand',
        background: 'none',
        picker: null,
        shapePage: null
    };
    let packs = {};
    let tick = 0;
    let request = 0;
    let shown = new Map();
    let effectCanvases = [];
    let pageSize = 1;

    function wornLook(source) {
        const look = { ...source };
        for (const slot of art.SLOTS) {
            const part = source[slot];
            if (part) {
                look[slot] = items.find(item => item.slot === slot && (part.item == null ? item.dress === part.dress : item.id === part.item))
                    ?? { id: null, name: '미등록 그림', slot, dress: part.dress };
                look[slot] = { ...look[slot], color: part.color };
            }
        }
        return look;
    }

    async function change(next) {
        const wanted = { kind: state.kind, version: state.version, ...next };
        const kinds = KINDS[wanted.kind].packs;
        const mine = ++request;
        root.setAttribute('aria-busy', 'true');
        ui.count.textContent = '그림을 읽는 중입니다.';
        try {
            const loaded = await Promise.all(kinds.map(kind => art.loadPack(bridge, kind, wanted.version)));
            if (mine !== request) {
                return;
            }
            if (wanted.kind !== state.kind) {
                ui.search.value = '';
            }
            packs = Object.fromEntries(kinds.map((kind, i) => [kind, loaded[i]]));
            Object.assign(state, wanted);
            root.removeAttribute('aria-busy');
            refresh();
        } catch {
            if (mine === request) {
                root.removeAttribute('aria-busy');
                ui.count.textContent = `${art.VERSION_NAMES[wanted.version]} ${KINDS[wanted.kind].title} 파일을 읽지 못했습니다.`;
            }
        }
    }

    function pose() {
        return {
            direction: state.direction,
            attacking: state.motion === 'attack',
            attack: state.motion === 'attack' ? tick % 2 : 0,
            step: state.motion === 'walk' ? tick % 4 : 0
        };
    }

    const facing = () => ({ direction: state.direction });
    const drawn = (look = state.look) => art.dressed(packs.character, look);
    const character = (look, characterPose, only) => art.characterPicture(packs.character, state.version, look, characterPose, only);
    const characterBox = area => art.characterBox(packs.character, state.version, area);

    function dropPicture(item, zoom, size) {
        const picture = art.itemPicture(packs.item, item.look, item.color);
        return picture && art.pictureCanvas(picture, zoom, size, size);
    }

    function itemIcon(entry, zoom, size) {
        return dropPicture(entry, zoom, size) ?? noPicture();
    }

    function wearEntries() {
        const slot = state.filter.wear;
        const listed = items.filter(item => item.slot === slot);
        const unlisted = art.wornParts(slot).flatMap(([name, base]) => (packs.character.parts[name]?.looks ?? [])
            .map((look, i) => ({ look, dress: base + i }))
            .filter(({ look, dress }) => look.frames.some(Boolean) && !dresses.has(`${slot}:${dress}`) && !(slot === 'armor' && dress < 2))
            .map(({ dress }) => ({ id: null, name: '미등록 그림', slot, dress, color: 0 })));
        return [...listed, ...unlisted].map(item => ({
            key: `${item.id ?? 'dress'}:${item.id ?? item.dress}`,
            item,
            id: item.id,
            number: item.dress,
            name: item.name,
            gender: item.gender,
            missing: !art.hasDress(packs.character, slot, item.dress),
            detail: `dress ${item.dress}` + (item.id == null ? '' : ` · 번호 ${item.id}${item.gender == null ? '' : item.gender ? ' · 여' : ' · 남'}`),
            draw() {
                const undyed = { gender: state.look.gender, hair: state.look.hair, hairColor: state.look.hairColor, face: state.look.face, [slot]: item };
                const canvas = element('canvas');
                art.paint(canvas, character(drawn(undyed)), characterBox('front'), art.LIST_ZOOM[state.version]);
                return canvas;
            }
        }));
    }

    function dropEntries() {
        const unlisted = packs.item.looks
            .map((look, i) => ({ id: null, name: '미등록 그림', look: look.frame ? i + 1 : null, color: 0 }))
            .filter(item => item.look && !itemLooks.has(item.look));
        return [...items, ...unlisted].map(item => ({
            key: `${item.id ?? 'look'}:${item.id ?? item.look}`,
            id: item.id,
            number: item.look,
            name: item.name,
            color: item.color,
            missing: !packs.item.looks[item.look - 1]?.frame,
            detail: `look ${item.look}`,
            draw: () => itemIcon(item, art.LIST_ZOOM[state.version], 60),
            drawLarge: () => itemIcon(item, art.STAGE_ZOOM[state.version] * 1.5, 200)
        }));
    }

    function mobEntry(mob) {
        const human = mob.character && mob.character.disguise == null ? drawn(mob.character) : null;
        const look = human ? null : mob.character?.disguise ?? mob.look;
        const color = mob.character ? mob.character.armorDye ?? 0 : mob.color;
        const draw = (area, walk, direction, zoom, width, height) => {
            const box = human ? characterBox(area) : art.mobBox(packs.mob, look, area);
            const picture = human
                ? character(human, { direction, step: (walk ?? 0) % 4 })
                : art.mobPicture(packs.mob, look, color, direction, walk);
            return art.pictureCanvas(picture, zoom, width, height, box);
        };
        return {
            key: mob.id == null ? `look:${mob.look}` : `${mob.npc ? 'npc' : 'mob'}:${mob.id}`,
            id: mob.id,
            number: look,
            name: mob.name,
            color,
            missing: !human && !art.hasMob(packs.mob, look),
            detail: (human ? '사람 모습' : `look ${look}`) + (mob.id == null ? '' : ` · ${mob.npc ? 'NPC' : '몹'} ${mob.id}`),
            draw: () => draw('front', null, art.FRONT, art.LIST_ZOOM[state.version], 150, 134),
            drawLarge: () => draw('all', state.motion === 'walk' ? tick : null, state.direction, art.STAGE_ZOOM[state.version], 350, 330)
        };
    }

    function mobEntries() {
        const filter = state.filter.mob;
        const listed = catalog.mobs.filter(mob => filter === 'every' || mob.npc === (filter === 'npc'));
        const unlisted = packs.mob.looks
            .map((_, i) => ({ id: null, name: '미등록 그림', look: i + 1, color: 0 }))
            .filter(mob => !mobLooks.has(mob.look) && art.hasMob(packs.mob, mob.look));
        return [...listed, ...unlisted].map(mobEntry);
    }

    function effectCanvas(effect, zoom, width, height) {
        const canvas = art.pictureCanvas(null, zoom, width, height, effect.box);
        effectCanvases.push({ canvas, effect, step: null });
        return canvas;
    }

    function effectEntries() {
        return packs.effect.looks.map((_, i) => {
            const id = i + 1;
            const usage = effects.get(id);
            const effect = art.effectOf(packs.effect, id);
            return {
                key: id,
                id: usage ? id : null,
                number: id,
                name: usage ? usage.spells.join(', ') || '이름 없음' : '미등록 그림',
                missing: !effect,
                detail: `이펙트 ${id}` + (effect ? ` · ${(effect.length / 1000).toFixed(1)}초` : ''),
                draw: () => effectCanvas(effect, art.LIST_ZOOM[state.version], 150, 134),
                drawLarge: () => effectCanvas(effect, art.STAGE_ZOOM[state.version], 350, 330)
            };
        }).filter(entry => entry.id != null || !entry.missing);
    }

    const ENTRIES = { wear: wearEntries, drop: dropEntries, mob: mobEntries, effect: effectEntries };

    function matches(entry) {
        const text = ui.search.value.trim();
        const listed = entry.id == null ? ui.unlisted.checked : ui.listed.checked;
        const found = !text || (/^\d+$/.test(text) ? String(entry.id) === text || String(entry.number) === text : entry.name.includes(text));
        const fits = state.kind !== 'wear' || !ui.sameGender.checked || entry.gender == null || entry.gender === state.look.gender;
        return listed && found && fits && (!ui.missing.checked || entry.missing);
    }

    function list(firstShown = null) {
        const entries = ENTRIES[state.kind]();
        shown = new Map(entries.map(entry => [entry.key, entry]));
        const id = entry => entry.id ?? UNNUMBERED;
        const picture = entry => entry.number ?? UNNUMBERED;
        const byId = ui.order.value === 'id' && KINDS[state.kind].numberOrder;
        const found = entries.filter(matches).sort((a, b) => (byId ? 0 : picture(a) - picture(b)) || id(a) - id(b) || picture(a) - picture(b));

        ui.grid.classList.toggle('looks-grid-dense', state.kind === 'drop');
        pageSize = getComputedStyle(ui.grid).gridTemplateColumns.split(' ').length * KINDS[state.kind].rows;
        const pages = Math.max(1, Math.ceil(found.length / pageSize));
        const page = Math.min(firstShown == null ? state.page[state.kind] : Math.floor(firstShown / pageSize), pages - 1);
        state.page[state.kind] = page;
        if (state.kind !== 'wear' && !shown.has(state.selected[state.kind]) && found.length) {
            state.selected[state.kind] = (found.find(entry => !entry.missing) ?? found[0]).key;
        }

        ui.count.textContent = `${found.length}개`;
        effectCanvases = effectCanvases.filter(({ canvas }) => ui.stage.contains(canvas));
        const cards = found.slice(page * pageSize, (page + 1) * pageSize).map(card);
        ui.grid.replaceChildren(...(cards.length ? cards : [element('span', 'looks-meta', '조건에 맞는 그림이 없습니다.')]));
        pager(ui.pager, page, pages, target => {
            state.page[state.kind] = target;
            list();
        });
    }

    function card(entry) {
        const created = button(null, () => choose(entry), 'looks-card');
        created.classList.toggle('looks-card-unlisted', entry.id == null);
        const image = element('span', 'looks-card-image');
        const missingText = state.kind !== 'wear' ? '그림 없음' : state.filter.wear === 'helmet' && state.version !== '651' ? '투구 안 그림' : '착용 그림 없음';
        image.append(entry.missing ? noPicture(missingText) : entry.draw());
        const drop = state.kind === 'wear' && entry.id != null && dropPicture(entry.item, state.version === '550' ? 1.6 : 1, 44);
        if (drop) {
            drop.className = 'looks-card-drop';
            image.append(drop);
        }
        const label = entry.id == null ? '미등록' : entry.name;
        created.title = `${label} · ${entry.detail}` + (state.kind === 'drop' && entry.id != null ? ` · 번호 ${entry.id}` : '');
        created.append(image, element('b', '', label), element('span', 'looks-meta', entry.detail));
        created.setAttribute('aria-pressed', state.kind === 'wear' ? isWorn(entry.item) : state.selected[state.kind] === entry.key);
        return created;
    }

    function isWorn(item) {
        const current = state.look[item.slot];
        return current != null && current.id === item.id && current.dress === item.dress;
    }

    function choose(entry) {
        if (state.kind === 'wear') {
            state.look[entry.item.slot] = isWorn(entry.item) ? null : entry.item;
            refresh();
        } else {
            state.selected[state.kind] = entry.key;
            list();
            panel();
            stage();
        }
    }

    const stageCanvas = element('canvas');

    function stage() {
        if (state.kind === 'wear') {
            art.paint(stageCanvas, character(drawn(), pose()), characterBox('all'), art.STAGE_ZOOM[state.version]);
            ui.stage.replaceChildren(stageCanvas);
            return;
        }
        const entry = shown.get(state.selected[state.kind]);
        effectCanvases = effectCanvases.filter(({ canvas }) => ui.grid.contains(canvas));
        ui.stage.replaceChildren(...(entry ? [entry.missing ? noPicture() : entry.drawLarge()] : []));
    }

    function details() {
        const entry = shown.get(state.selected[state.kind]);
        if (!entry) {
            ui.info.replaceChildren();
            return;
        }
        const colored = entry.id != null && entry.color != null ? ` · 색 ${entry.color}` : '';
        const lines = [
            element('b', '', entry.name),
            element('p', 'looks-meta', entry.detail + (state.kind === 'drop' && entry.id != null ? ` · 번호 ${entry.id}` : '') + colored)
        ];
        const same = [...shown.values()].filter(other => other !== entry && other.id != null && other.number != null && other.number === entry.number);
        if (same.length) {
            const rest = same.length > SAME_LOOK_NAMES ? ` 외 ${same.length - SAME_LOOK_NAMES}개` : '';
            lines.push(element('p', 'looks-meta', `같은 그림 번호: ${same.slice(0, SAME_LOOK_NAMES).map(other => other.name).join(', ')}${rest}`));
        }
        if (entry.missing) {
            lines.push(element('p', 'looks-meta', `${art.VERSION_NAMES[state.version]}에는 이 그림이 없습니다.`));
        }
        ui.info.replaceChildren(...lines);
    }

    function panel() {
        const wearing = state.kind === 'wear';
        ui.stage.dataset.background = state.background;
        chips(ui.backgrounds, [['none', '투명'], ['checked', '체크무늬'], ['light', '밝게']], state.background, background => {
            state.background = background;
            panel();
        });
        chips(ui.versions, Object.entries(art.VERSION_NAMES), state.version, version => change({ version }));
        const motions = [['stand', '서기'], ['walk', '걷기'], ...(wearing ? [['attack', '공격']] : [])];
        chips(ui.motions, motions, !wearing && state.motion === 'attack' ? 'stand' : state.motion, motion => {
            state.motion = motion;
            tick = 0;
            panel();
            stage();
        });
        ui.motionRow.classList.toggle('looks-unseen', !wearing && state.kind !== 'mob');
        ui.slots.hidden = !wearing;
        ui.person.hidden = !wearing;
        ui.info.hidden = wearing;
        if (wearing) {
            slots();
            person();
        } else {
            details();
        }
    }

    function togglePicker(picker) {
        state.picker = state.picker === picker ? null : picker;
        state.shapePage = null;
        panel();
    }

    function slots() {
        ui.slots.replaceChildren(...art.SLOTS
            .filter(slot => slot !== 'accessory' || state.look.accessory)
            .flatMap(slot => {
                const item = state.look[slot];
                const dyeable = item != null || slot === 'armor';
                const row = [slotRow(slot, item, dyeable)];
                if (dyeable && state.picker === slot) {
                    row.push(dyes(slot, state.look[`${slot}Dye`] ?? null, item?.color ?? 0));
                }
                return row;
            }));
    }

    function slotRow(slot, item, dyeable) {
        const row = element('div', 'looks-slot');
        const dye = state.look[`${slot}Dye`];
        const color = button(dye == null ? `기본 ${item?.color ?? 0}` : `염색 ${dye}`, () => togglePicker(slot), 'looks-choice');
        color.classList.toggle('looks-choice-changed', dye != null);
        color.setAttribute('aria-expanded', state.picker === slot);
        row.append(element('span', 'looks-meta', SLOT_NAMES[slot]));
        if (!item) {
            row.append(element('span'), element('span', 'looks-meta', '비어 있음'), dyeable ? color : element('span'), element('span'));
            return row;
        }
        const text = element('div', 'looks-slot-text', item.name);
        text.title = item.name;
        const problem = slotProblem(slot, item);
        const numbers = `${number(item)} · dress ${item.dress}`;
        const line = element('div', problem ? 'looks-meta looks-problem' : 'looks-meta', problem ?? numbers);
        line.title = numbers;
        text.append(line);
        const remove = button('✕', () => {
            state.look[slot] = null;
            refresh();
        });
        remove.setAttribute('aria-label', `${SLOT_NAMES[slot]} 벗기기`);
        row.append(item.look == null ? element('span') : itemIcon(item, state.version === '550' ? 1.6 : 1, 44), text, color, remove);
        return row;
    }

    function slotProblem(slot, item) {
        const version = art.VERSION_NAMES[state.version];
        if (!art.hasDress(packs.character, slot, item.dress)) {
            return ['helmet', 'accessory'].includes(slot) && state.version !== '651'
                ? `${version}은 ${SLOT_NAMES[slot]}를 안 그림`
                : `${version}에 착용 그림 없음`;
        }
        if (item.gender != null && item.gender !== state.look.gender) {
            return `${item.gender ? '여자' : '남자'} 전용`;
        }
        return null;
    }

    function person() {
        const { look, version, picker } = state;
        chips(ui.genders, [[0, '남'], [1, '여']], look.gender, gender => {
            look.gender = gender;
            refresh();
        });
        const absent = !art.hairNumbers(packs.character).includes(look.hair);
        ui.hair.textContent = `머리 ${look.hair}`;
        ui.hair.classList.toggle('looks-problem', absent);
        ui.hair.title = absent ? `${art.VERSION_NAMES[version]}에는 머리 ${look.hair}번 그림이 없습니다.` : '';
        ui.hair.setAttribute('aria-expanded', picker === 'hair');
        ui.hairColor.textContent = look.hairColor ? `머리색 ${look.hairColor}` : '머리색 기본';
        ui.hairColor.classList.toggle('looks-choice-changed', look.hairColor !== 0);
        ui.hairColor.setAttribute('aria-expanded', picker === 'hairColor');
        ui.face.textContent = `얼굴 ${look.face}`;
        ui.face.classList.toggle('looks-unused', version !== '651');
        ui.face.setAttribute('aria-expanded', picker === 'face');
        if (picker === 'hairColor') {
            ui.personPicker.replaceChildren(dyes('hairColor', look.hairColor || null, 0));
        } else if (picker === 'hair' || picker === 'face') {
            ui.personPicker.replaceChildren(shapes(picker));
        } else {
            ui.personPicker.replaceChildren();
        }
    }

    function dyes(target, current, base) {
        const hair = target === 'hairColor';
        const host = element('div', 'looks-picker');
        const top = element('div', 'looks-picker-top');
        const grid = element('div', 'looks-swatches');
        const choose = color => {
            if (hair) {
                state.look.hairColor = color ?? 0;
            } else {
                state.look[`${target}Dye`] = color;
            }
            panel();
            stage();
        };
        const reset = button(hair ? '기본 머리색으로' : `아이템 색(${base})으로`, () => choose(null));
        reset.setAttribute('aria-pressed', current == null);
        top.append(reset);
        if (target === 'accessory') {
            top.append(element('span', 'looks-meta', '서버가 아직 쓰지 않는 그림입니다'));
        } else if (target === 'helmet') {
            top.append(element('span', 'looks-meta', '서버는 투구 염색을 지원하지 않습니다'));
        }

        const seen = new Set();
        for (let color = 0; color < art.COLORS; color++) {
            const look = drawn();
            look[hair ? 'hairColor' : `${target}Color`] = color;
            if (hair || target === 'accessory') {
                delete look.helmet;
            }
            const picture = character(look, facing(), hair ? 'h' : SLOT_LAYERS[target]);
            seen.add(picture && String(picture.image.data));
            const swatch = button(null, () => choose(hair && color === 0 ? null : color), 'looks-swatch');
            const frame = element('span', 'looks-swatch-image');
            if (picture) {
                frame.append(art.pictureCanvas(picture, state.version === '550' ? 1.6 : 1, 36, 54));
            }
            swatch.append(frame, element('span', 'looks-meta', color));
            swatch.setAttribute('aria-label', `색 ${color}`);
            swatch.setAttribute('aria-pressed', (current ?? base % art.COLORS) === color);
            grid.append(swatch);
        }
        if (seen.size === 1) {
            top.append(element('span', 'looks-meta', '염색되는 부분 없음'));
        }
        host.append(top, grid);
        return host;
    }

    function shapes(target) {
        const { look, version } = state;
        const host = element('div', 'looks-picker');
        const body = element('div', 'looks-shapes');
        const pages = element('div', 'looks-pager');
        if (target === 'face' && version !== '651') {
            host.append(element('div', 'looks-picker-top looks-meta', `${art.VERSION_NAMES[version]}은 얼굴이 머리 그림에 포함돼 있습니다.`), body, pages);
            return host;
        }

        const numbers = target === 'hair' ? art.hairNumbers(packs.character) : packs.character.parts.face.looks.map((_, i) => i);
        const count = Math.ceil(numbers.length / SHAPES_PER_PAGE);
        const page = Math.min(state.shapePage ?? Math.max(0, Math.floor(numbers.indexOf(look[target]) / SHAPES_PER_PAGE)), count - 1);
        const grid = element('div', 'looks-swatches looks-swatches-large');
        for (const shape of numbers.slice(page * SHAPES_PER_PAGE, (page + 1) * SHAPES_PER_PAGE)) {
            const tried = { ...drawn(), [target]: shape };
            delete tried.helmet;
            const swatch = button(null, () => {
                look[target] = shape;
                refresh();
            }, 'looks-swatch');
            const frame = element('span', 'looks-swatch-image');
            const canvas = element('canvas');
            art.paint(canvas, character(tried, facing(), 'hf'), characterBox('head'), version === '550' ? 1.6 : 0.8);
            frame.append(canvas);
            swatch.append(frame, element('span', 'looks-meta', shape));
            swatch.setAttribute('aria-label', `${target === 'hair' ? '머리' : '얼굴'} ${shape}`);
            swatch.setAttribute('aria-pressed', look[target] === shape);
            grid.append(swatch);
        }
        body.append(grid);
        pager(pages, page, count, wanted => {
            state.shapePage = wanted;
            panel();
        });
        host.append(element('div', 'looks-picker-top looks-meta', shapeSummary(target, numbers)), body, pages);
        return host;
    }

    function shapeSummary(target, numbers) {
        const { look, version } = state;
        if (target === 'hair' && !numbers.includes(look.hair)) {
            return `머리 ${numbers.length}가지 · ${art.VERSION_NAMES[version]}에는 ${look.hair}번이 없습니다`;
        }
        const covered = look.helmet && version === '651' ? ' · 투구를 쓰면 머리가 가려집니다' : '';
        return `${target === 'hair' ? '머리' : '얼굴'} ${numbers.length}가지${covered}`;
    }

    function refresh() {
        const kind = KINDS[state.kind];
        chips(ui.kinds, Object.entries(KINDS).map(([key, { title }]) => [key, title]), state.kind, next => {
            if (next !== state.kind) {
                change({ kind: next });
            }
        });
        ui.description.textContent = kind.description;
        ui.listedName.textContent = kind.registered;
        ui.numberOrder.textContent = kind.numberOrder ?? '';
        ui.order.classList.toggle('looks-unseen', !kind.numberOrder);
        ui.sameGenderRow.classList.toggle('looks-unseen', state.kind !== 'wear');
        chips(ui.filters, kind.filters, state.filter[state.kind], filter => {
            state.filter[state.kind] = filter;
            state.page[state.kind] = 0;
            refresh();
        });
        list();
        panel();
        stage();
    }

    function search() {
        state.page[state.kind] = 0;
        list();
        panel();
        stage();
    }

    function delayed(action) {
        let timer;
        return () => {
            clearTimeout(timer);
            timer = setTimeout(action, INPUT_DELAY);
        };
    }

    function turn(steps) {
        state.direction = (state.direction + steps) % 4;
        panel();
        stage();
    }

    function save() {
        let canvas = ui.stage.querySelector('canvas');
        let name = 'character';
        if (state.kind === 'wear') {
            canvas = art.pictureCanvas(character(drawn(), pose()), 1, Infinity, Infinity);
        } else if (canvas) {
            const { number: look, key } = shown.get(state.selected[state.kind]);
            name = `${state.kind}-${look ?? String(key).replace(':', '-')}`;
        }
        if (canvas) {
            const link = element('a');
            link.download = `${name}.png`;
            link.href = canvas.toDataURL('image/png');
            link.click();
        }
    }

    const loaded = action => () => {
        if (!root.hasAttribute('aria-busy') && packs[KINDS[state.kind].packs[0]]) {
            action();
        }
    };

    ui.search.oninput = delayed(loaded(search));
    for (const option of [ui.listed, ui.unlisted, ui.order, ui.sameGender, ui.missing]) {
        option.onchange = loaded(search);
    }
    ui.hair.onclick = loaded(() => togglePicker('hair'));
    ui.hairColor.onclick = loaded(() => togglePicker('hairColor'));
    ui.face.onclick = loaded(() => togglePicker('face'));
    ui.turnLeft.onclick = loaded(() => turn(1));
    ui.turnRight.onclick = loaded(() => turn(3));
    ui.save.onclick = loaded(save);
    ui.undress.onclick = loaded(() => {
        for (const slot of art.SLOTS) {
            state.look[slot] = null;
        }
        refresh();
    });
    ui.undye.onclick = loaded(() => {
        for (const slot of art.SLOTS) {
            state.look[`${slot}Dye`] = null;
        }
        state.look.hairColor = 0;
        refresh();
    });

    const resized = delayed(loaded(() => list(state.page[state.kind] * pageSize)));
    window.addEventListener('resize', resized);
    const walking = setInterval(loaded(() => {
        if (state.kind === 'wear' && state.motion !== 'stand' || state.kind === 'mob' && state.motion === 'walk') {
            tick++;
            stage();
        }
    }), WALK_INTERVAL);
    const playing = setInterval(loaded(() => {
        for (const entry of state.kind === 'effect' ? effectCanvases : []) {
            const step = art.effectStep(entry.effect, performance.now());
            if (step !== entry.step) {
                entry.step = step;
                const { box } = entry.effect;
                const picture = art.effectPicture(packs.effect, entry.effect, step);
                const context = entry.canvas.getContext('2d');
                context.clearRect(0, 0, box.width, box.height);
                if (picture) {
                    context.putImageData(picture.image, picture.left - box.left, picture.top - box.top);
                }
            }
        }
    }), EFFECT_INTERVAL);

    change({});

    return {
        dispose() {
            request++;
            window.removeEventListener('resize', resized);
            clearInterval(walking);
            clearInterval(playing);
        }
    };
}
