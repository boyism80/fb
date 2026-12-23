export const VERSIONS = ['550', '565', '651'];
export const VERSION_NAMES = { 550: '5.50', 565: '5.65', 651: '6.51' };
export const SLOTS = ['armor', 'weapon', 'shield', 'helmet', 'accessory'];
export const STAGE_ZOOM = { 550: 3, 565: 2, 651: 2 };
export const LIST_ZOOM = { 550: 2, 565: 1, 651: 1 };
export const FRONT = 2;
export const COLORS = 32;

const NOTHING_WORN = 0xffff;
const RANGE = 10000;
const OLD_HAIR_START = 900;
const FIRST_DYED = 48;
const DYE_STEP = 8;

const STAND_ORDER = [0, 12, 32, 52, 12];
const ATTACK_ORDER = [24, 24, 44, 64, 24];
const ATTACK_FRAME = [12, 12, 20, 28, 12];
const WALK_STEP = [0, 1, 0, 2];
const WEAPON_PARTS = [null, 'sword', 'spear', 'bow', 'fan'];
const SHIELD_BEHIND_BODY = new Set([14, 50, 52, 59, 60, 115, 116, 117, 118, 123, 124, 125, 126, 127, 149, 150, 155]);
const SHIELD_BEHIND_ORDERS = new Set([0, 1, 12, 13, 25]);

const FACING_FRAME = 6;
const FACING_FRAMES = { body: [6, 18, 38, 58], head: [6, 18, 38, 58], headsp: [6, 18, 38, 58] };
const LAYERED_FACING_FRAMES = { body: [6, 18] };

const packs = new Map();
const incoming = new Map();

export function receivePack(name, stream) {
    incoming.set(name, stream.arrayBuffer());
}

export function loadPack(bridge, kind, version) {
    const name = `${kind}-${version}`;
    if (!packs.has(name)) {
        const pack = requestPack(bridge, name);
        packs.set(name, pack);
        pack.catch(() => packs.delete(name));
    }
    return packs.get(name);
}

async function requestPack(bridge, name) {
    if (!await bridge.invokeMethodAsync('SendPack', name)) {
        throw new Error(`${name} is missing`);
    }
    const packed = await incoming.get(name);
    incoming.delete(name);
    const buffer = await unzip(packed);
    const length = new DataView(buffer).getUint32(0, true);
    const looks = JSON.parse(new TextDecoder().decode(new Uint8Array(buffer, 4, length)));
    return openPack(looks, new Uint8Array(buffer, 4 + length));
}

function unzip(buffer) {
    return new Response(new Blob([buffer]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
}

function openPack({ sizes, looks }, pixels) {
    const frames = [];
    let offset = 0;
    for (let i = 0; i < sizes.length; i += 2) {
        frames.push({ width: sizes[i], height: sizes[i + 1], offset });
        offset += sizes[i] * sizes[i + 1];
    }
    const sets = looks.parts ? Object.values(looks.parts) : [looks];
    for (const set of sets) {
        set.palettes = set.palettes.map(text => Uint8Array.from(atob(text), c => c.charCodeAt(0)));
    }
    return { ...looks, frames, pixels, boxes: new Map() };
}

export function layer(pack, frame, palette, color = 0) {
    const [id, left, top] = frame;
    return { pixels: pack.pixels, ...pack.frames[id], left, top, palette, color };
}

export function boxOf(layers) {
    if (!layers.length) {
        return null;
    }
    const left = Math.min(...layers.map(l => l.left));
    const top = Math.min(...layers.map(l => l.top));
    return {
        left,
        top,
        width: Math.max(...layers.map(l => l.left + l.width)) - left,
        height: Math.max(...layers.map(l => l.top + l.height)) - top
    };
}

export function compose(layers) {
    const box = boxOf(layers);
    if (!box) {
        return null;
    }
    const image = new ImageData(box.width, box.height);
    for (const { pixels, offset, width, height, left, top, palette, color } of layers) {
        for (let i = 0; i < width * height; i++) {
            let index = pixels[offset + i];
            if (!index) {
                continue;
            }
            if (color && index >= FIRST_DYED) {
                index = (index + DYE_STEP * color) & 0xff;
            }
            const x = left - box.left + i % width;
            const y = top - box.top + Math.floor(i / width);
            const target = (y * box.width + x) * 4;
            image.data[target] = palette[index * 3];
            image.data[target + 1] = palette[index * 3 + 1];
            image.data[target + 2] = palette[index * 3 + 2];
            image.data[target + 3] = 0xff;
        }
    }
    return { ...box, image };
}

export function paint(canvas, picture, box, zoom) {
    canvas.width = box.width;
    canvas.height = box.height;
    canvas.style.width = `${box.width * zoom}px`;
    canvas.style.height = `${box.height * zoom}px`;
    if (picture) {
        canvas.getContext('2d').putImageData(picture.image, picture.left - box.left, picture.top - box.top);
    }
}

export function pictureCanvas(picture, zoom, maxWidth, maxHeight, box = picture) {
    const canvas = document.createElement('canvas');
    paint(canvas, picture, box, Math.min(zoom, maxWidth / box.width, maxHeight / box.height));
    return canvas;
}

const isLayered = version => version === '651';

const weaponRange = weapon => weapon < 4 * RANGE ? Math.floor(weapon / RANGE) + 1 : 0;

export function partOf(slot, dress) {
    switch (slot) {
        case 'armor': return ['body', dress];
        case 'weapon': return [WEAPON_PARTS[weaponRange(dress)], dress % RANGE];
        case 'shield': return dress < RANGE ? ['shield', dress] : ['arrow', dress - RANGE];
        case 'helmet': return ['helmet', dress];
        default: return dress < RANGE ? ['ace1', dress] : ['ace2', dress - RANGE];
    }
}

export function wornParts(slot) {
    switch (slot) {
        case 'armor': return [['body', 0]];
        case 'weapon': return [['sword', 0], ['spear', RANGE], ['bow', 2 * RANGE], ['fan', 3 * RANGE]];
        case 'shield': return [['shield', 0], ['arrow', RANGE]];
        case 'helmet': return [['helmet', 0]];
        default: return [['ace1', 0], ['ace2', RANGE]];
    }
}

export function hasDress(pack, slot, dress) {
    const [part, index] = partOf(slot, dress);
    return index < (pack.parts[part]?.looks.length ?? 0);
}

export function hairNumbers(pack) {
    const { hair, head, headsp } = pack.parts;
    if (hair) {
        return hair.looks.map((_, i) => i);
    }
    return [...head.looks.map((_, i) => i), ...headsp.looks.map((_, i) => OLD_HAIR_START + i)];
}

function characterParts(pack, version, look, pose) {
    const { direction = FRONT, attacking = false, attack = 0, step = 0 } = pose;
    const weapon = look.weapon ?? NOTHING_WORN;
    const range = weaponRange(weapon);
    const body = look.armor || look.gender;
    const stand = 3 * direction + WALK_STEP[step];
    const swing = attack + 2 * direction;
    const orderIndex = attacking ? ATTACK_ORDER[range] + swing : STAND_ORDER[range] + stand;
    const gearFrame = attacking ? 12 + swing : stand;
    const parts = {};

    if (!isLayered(version)) {
        const usual = look.hair < pack.parts.head.looks.length;
        parts.h = [usual ? 'head' : 'headsp', usual ? look.hair : look.hair - OLD_HAIR_START, orderIndex, look.hairColor];
        parts.b = ['body', body, orderIndex, look.armorColor];
        if (look.shield != null) {
            parts.s = ['shield', look.shield, gearFrame, look.shieldColor];
        }
        if (range) {
            parts.w = [...partOf('weapon', weapon), gearFrame, look.weaponColor];
        }
        return [pack.order[orderIndex], parts];
    }

    const frame = attacking ? ATTACK_FRAME[range] + swing : stand;
    const bodyFrame = attacking || weapon !== NOTHING_WORN ? frame + 12 : frame;
    parts.f = ['face', look.face, frame, look.hairColor];
    parts.b = ['body', body, bodyFrame, look.armorColor];
    if (look.helmet != null) {
        parts.c = ['helmet', look.helmet, frame, look.helmetColor];
    } else {
        parts.h = ['hair', look.hair, frame, look.hairColor];
    }
    if (look.shield != null) {
        parts.s = [...partOf('shield', look.shield), gearFrame, look.shieldColor];
    }
    if (range) {
        parts.w = [...partOf('weapon', weapon), gearFrame, look.weaponColor];
    }
    if (look.accessory != null && (look.accessory < RANGE || look.helmet == null)) {
        parts[look.accessory < RANGE ? '1' : '2'] = [...partOf('accessory', look.accessory), frame, look.accessoryColor];
    }

    const arrow = look.shield >= RANGE && look.shield < 2 * RANGE;
    let order = (arrow ? pack.arrowOrder : pack.order)[orderIndex];
    if (SHIELD_BEHIND_ORDERS.has(orderIndex) && SHIELD_BEHIND_BODY.has(body) && order.includes('s')) {
        order = order.replace('b', 'sb').slice(0, 8);
    }
    return [order, parts];
}

export function characterPicture(pack, version, look, pose = {}, only = null) {
    const [order, parts] = characterParts(pack, version, look, pose);
    const layers = [];
    for (const key of order) {
        if (!parts[key] || only && !only.includes(key)) {
            continue;
        }
        const [name, index, frameIndex, color] = parts[key];
        const part = pack.parts[name];
        const dress = part?.looks[index];
        const frame = dress?.frames[frameIndex];
        if (frame) {
            layers.push(layer(pack, frame, part.palettes[dress.palette], color));
        }
    }
    return compose(layers);
}

export function characterBox(pack, version, area) {
    if (!pack.boxes.has(area)) {
        pack.boxes.set(area, measureCharacter(pack, version, area));
    }
    return pack.boxes.get(area);
}

function measureCharacter(pack, version, area) {
    const facing = isLayered(version) ? LAYERED_FACING_FRAMES : FACING_FRAMES;
    let left = 0;
    let top = 0;
    let right = 0;
    let bottom = 0;
    for (const [name, part] of Object.entries(pack.parts)) {
        if (area === 'head' && !['head', 'hair', 'face'].includes(name)) {
            continue;
        }
        const wanted = area === 'all' ? null : facing[name] ?? [FACING_FRAME];
        for (const { frames } of part.looks) {
            for (const frame of wanted ? wanted.map(i => frames[i]) : frames) {
                if (frame) {
                    const { width, height } = pack.frames[frame[0]];
                    left = Math.min(left, frame[1]);
                    top = Math.min(top, frame[2]);
                    right = Math.max(right, frame[1] + width);
                    bottom = Math.max(bottom, frame[2] + height);
                }
            }
        }
    }
    const half = Math.max(-left, right);
    return { left: -half, top, width: half * 2, height: bottom - top };
}

export function itemPicture(pack, look, color) {
    const item = pack.looks[look - 1];
    return item?.frame ? compose([layer(pack, item.frame, pack.palettes[item.palette], color)]) : null;
}

export function hasMob(pack, look) {
    return pack.looks[look - 1]?.animations.some(frames => frames.some(Boolean)) ?? false;
}

export function mobPicture(pack, look, color, direction = FRONT, walk = null) {
    const { palette, animations } = pack.looks[look - 1];
    const walking = walk != null && animations[4 + direction].some(Boolean);
    const frames = animations[walking ? 4 + direction : direction];
    const frame = frames[(walk ?? 0) % Math.max(1, frames.length)] ?? animations.flat().find(Boolean);
    return compose([layer(pack, frame, pack.palettes[palette], color)]);
}

export function mobBox(pack, look, area) {
    const { animations } = pack.looks[look - 1];
    const every = animations.flat().filter(Boolean);
    const frames = area === 'all' ? every : [animations[FRONT].find(Boolean) ?? every[0]];
    return boxOf(frames.map(frame => layer(pack, frame, null)));
}

export function effectOf(pack, number) {
    const layers = pack.looks[number - 1];
    if (!layers) {
        return null;
    }
    if (!pack.boxes.has(number)) {
        const frames = layers.flat().filter(entry => entry.frame).map(entry => layer(pack, entry.frame, null));
        const ends = [];
        for (const { delay } of layers.reduce((a, b) => b.length > a.length ? b : a)) {
            ends.push((ends.at(-1) ?? 0) + Math.max(20, delay));
        }
        pack.boxes.set(number, frames.length ? { layers, ends, length: ends.at(-1), box: boxOf(frames) } : null);
    }
    return pack.boxes.get(number);
}

export function effectStep(effect, time) {
    const now = time % effect.length;
    return effect.ends.findIndex(end => now < end);
}

export function effectPicture(pack, effect, step) {
    return compose(effect.layers
        .map(entries => entries[step])
        .filter(entry => entry?.frame)
        .map(entry => layer(pack, entry.frame, pack.palettes[entry.palette])));
}

export function dressed(pack, look) {
    const drawn = { gender: look.gender, hair: look.hair, hairColor: look.hairColor, face: look.face, armorColor: look.armorDye ?? 0 };
    for (const slot of SLOTS) {
        const worn = look[slot];
        if (worn && hasDress(pack, slot, worn.dress)) {
            drawn[slot] = worn.dress;
            drawn[`${slot}Color`] = look[`${slot}Dye`] ?? worn.color;
        }
    }
    return drawn;
}
