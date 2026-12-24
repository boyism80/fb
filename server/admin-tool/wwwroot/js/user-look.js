import * as art from './client-art.js';

export function open(root, bridge, look) {
    showIcons(root, bridge).catch(console.warn);
    if (look) {
        showCharacter(root, bridge, look);
    }
}

export async function showFace(root, bridge, look) {
    if (look.disguise != null) {
        return;
    }
    const version = art.VERSIONS[0];
    const characters = await art.loadPack(bridge, 'character', version).catch(console.warn);
    const head = characters && art.characterPicture(characters, version, art.dressed(characters, look), {}, 'h');
    if (!head) {
        return;
    }
    const canvas = root.querySelector('canvas');
    const { clientWidth, clientHeight } = root.parentElement;
    const fit = Math.min(art.LIST_ZOOM[version], clientWidth / head.width);
    const zoom = fit < 1 ? fit : Math.floor(fit);
    const face = { ...head, height: Math.min(head.height, Math.floor(clientHeight / zoom)) };
    art.paint(canvas, head, face, zoom);
    canvas.hidden = false;
    root.firstElementChild.hidden = true;
}

async function showIcons(root, bridge) {
    const icons = root.querySelectorAll('canvas[data-look]');
    if (!icons.length) {
        return;
    }
    const items = await art.loadPack(bridge, 'item', art.VERSIONS[0]);
    for (const icon of icons) {
        const picture = art.itemPicture(items, Number(icon.dataset.look), Number(icon.dataset.color));
        if (picture) {
            art.paint(icon, picture, picture, 1);
        }
    }
}

function showCharacter(root, bridge, look) {
    const canvas = root.querySelector('[data-ui=character]');
    const notice = root.querySelector('[data-ui=notice]');
    const select = root.querySelector('[data-ui=version]');
    let direction = art.FRONT;

    const draw = async () => {
        const version = select.value;
        let packs;
        try {
            packs = await Promise.all([
                art.loadPack(bridge, 'character', version),
                look.disguise == null ? null : art.loadPack(bridge, 'mob', version)
            ]);
        } catch {
            packs = null;
        }
        if (version !== select.value) {
            return;
        }
        notice.textContent = '';
        canvas.hidden = false;
        if (!packs) {
            canvas.hidden = true;
            notice.textContent = '그림 파일을 읽지 못했습니다.';
            return;
        }

        const [characters, mobs] = packs;
        const box = art.characterBox(characters, version, 'all');
        const zoom = art.STAGE_ZOOM[version];
        if (look.disguise == null) {
            const hair = version === '651' ? look.hair & 0xff : look.hair;
            const worn = { ...art.dressed(characters, look), hair };
            art.paint(canvas, art.characterPicture(characters, version, worn, { direction }), box, zoom);
        } else if (art.hasMob(mobs, look.disguise)) {
            const mob = art.mobBox(mobs, look.disguise, 'all');
            const fit = Math.min(zoom, box.width * zoom / mob.width, box.height * zoom / mob.height);
            art.paint(canvas, art.mobPicture(mobs, look.disguise, look.armorDye ?? 0, direction), mob, fit);
        } else {
            canvas.hidden = true;
            notice.textContent = `변신 그림 ${look.disguise}번이 없습니다.`;
        }
    };
    const turn = steps => () => {
        direction = (direction + steps) % 4;
        draw();
    };
    select.onchange = draw;
    root.querySelector('[data-ui=turnLeft]').onclick = turn(1);
    root.querySelector('[data-ui=turnRight]').onclick = turn(3);
    draw();
}
