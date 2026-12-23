import * as art from './client-art.js';

const VERSION = '550';

export function open(root, bridge, look) {
    show(root, bridge, look).catch(console.warn);
}

async function show(root, bridge, look) {
    const icons = root.querySelectorAll('canvas[data-look]');
    const load = (kind, needed) => needed ? art.loadPack(bridge, kind, VERSION) : null;
    const [characters, mobs, items] = await Promise.all([
        load('character', look), load('mob', look?.disguise != null), load('item', icons.length > 0)
    ]);

    for (const icon of icons) {
        const picture = art.itemPicture(items, Number(icon.dataset.look), Number(icon.dataset.color));
        if (picture) {
            art.paint(icon, picture, picture, 1);
        }
    }
    if (look) {
        showCharacter(root, characters, mobs, look);
    }
}

function showCharacter(root, characters, mobs, look) {
    const canvas = root.querySelector('[data-ui=character]');
    const notice = root.querySelector('[data-ui=notice]');
    let direction = art.FRONT;

    const draw = () => {
        const box = art.characterBox(characters, VERSION, 'all');
        if (look.disguise == null) {
            art.paint(canvas, art.characterPicture(characters, VERSION, art.dressed(characters, look), { direction }), box, art.STAGE_ZOOM[VERSION]);
        } else if (art.hasMob(mobs, look.disguise)) {
            const mob = art.mobBox(mobs, look.disguise, 'all');
            const zoom = Math.min(art.STAGE_ZOOM[VERSION], box.width * art.STAGE_ZOOM[VERSION] / mob.width, box.height * art.STAGE_ZOOM[VERSION] / mob.height);
            art.paint(canvas, art.mobPicture(mobs, look.disguise, look.armorDye ?? 0, direction), mob, zoom);
        } else {
            notice.textContent = `변신 그림 ${look.disguise}번이 없습니다.`;
        }
    };
    const turn = steps => () => {
        direction = (direction + steps) % 4;
        draw();
    };
    root.querySelector('[data-ui=turnLeft]').onclick = turn(1);
    root.querySelector('[data-ui=turnRight]').onclick = turn(3);
    draw();
}
