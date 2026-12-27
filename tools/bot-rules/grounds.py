import argparse
import json
import re
import struct
from pathlib import Path

from castle import admits
from lua import lua_value, model
from skills import skills

ROOT = Path(__file__).resolve().parents[2]
JSON = ROOT / 'server' / 'game' / 'json'
MAPS = ROOT / 'server' / 'game' / 'maps'
OUTPUT = ROOT / 'scripts' / 'crew' / 'data' / 'hunting.lua'
COMBAT = ROOT / 'scripts' / 'crew' / 'data' / 'combat.lua'
HITTING = set(re.findall(r'(\w+)\s*=\s*\{\s*hits\s*=\s*true', COMBAT.read_text(encoding='utf-8')))
SERIES = re.compile(r'^(.*?)(\d+)(\D*)$')
HUNTING_GROUND = 0x10
ENABLE_PK = 0x20


def milliseconds(value):
    if not value:
        return 0
    hours, minutes, seconds = value.split(':')
    if '.' in hours:
        days, hours = hours.split('.')
        hours = int(days) * 24 + int(hours)
    return int(round((int(hours) * 3600 + int(minutes) * 60 + float(seconds)) * 1000))


def hunting(option):
    if isinstance(option, str):
        return option == 'HUNTING_GROUND'
    flags = int(option or 0)
    return flags & HUNTING_GROUND != 0 and flags & ENABLE_PK == 0


def map_area(key):
    path = MAPS / f'{int(key):06}.map'
    if path.exists() is False:
        return 0
    with path.open('rb') as file:
        header = file.read(4)
    if len(header) < 4:
        return 0
    width, height = struct.unpack('>HH', header)
    return width * height


def floor(key, rows, mobs, maps):
    counts = {}
    flows = {}
    supply = 0.0
    for row in rows:
        mob = mobs.get(str(row['mob']))
        if mob is None or mob.get('invincible') or row.get('count', 0) <= 0:
            continue
        counts[row['mob']] = counts.get(row['mob'], 0) + row['count']
        rezen = milliseconds(row.get('rezen'))
        if rezen > 0:
            supply += row['count'] * 1000.0 / rezen
            flows[row['mob']] = flows.get(row['mob'], 0.0) + row['count'] / rezen
    if not counts:
        return None

    area = map_area(key)
    hitting = [mobs[str(mob)] for mob in counts if mobs[str(mob)].get('attack_type') in HITTING]
    return {
        'map': int(key),
        'name': maps[key]['name'],
        'mobs': [{'id': mob, 'count': count, 'rezen': round(count / flows[mob]) if mob in flows else 0}
                 for mob, count in sorted(counts.items())],
        'exp': sum(mobs[str(mob)].get('exp', 0) * count for mob, count in counts.items()),
        'rank': max((mob['damage']['max'] for mob in hitting), default=0),
        'supply': round(supply, 4),
        'density': round(sum(counts.values()) / area, 4) if area > 0 else 0,
    }


def loot(drop, items):
    slots = 0.0
    for entry in drop.get('dsl', []):
        params = entry.get('Params') or []
        if entry.get('Header') != 'item' or len(params) < 5 or params[0] not in items or items[params[0]].get('type') == 'CASH':
            continue
        chance = (params[4] or 0) / 100
        count = params[1] or 1
        slots += chance * count / max(1, items[params[0]].get('capacity') or 1)
    return round(slots, 6)


def drops(drop, items):
    found = []
    for entry in drop.get('dsl', []):
        params = entry.get('Params') or []
        if entry.get('Header') != 'item' or len(params) < 5 or params[0] not in items or items[params[0]].get('type') == 'CASH':
            continue
        found.append({'name': items[params[0]]['name'], 'count': params[1] or 1,
                      'chance': round((params[4] or 0) / 100, 6),
                      'capacity': max(1, items[params[0]].get('capacity') or 1)})
    return found


def passages(result):
    warps = json.loads((JSON / 'warp.json').read_text(encoding='utf-8'))
    incoming = {}
    for source, rows in warps.items():
        for row in rows:
            dest = row.get('dest') or {}
            params = dest.get('Params') or []
            if dest.get('Header') == 'map' and params:
                incoming.setdefault(int(params[0]), set()).add(int(source))
    floors = {}
    for bundle in result:
        for found in bundle['floors']:
            floors.setdefault(found['map'], found)
    for bundle in result:
        own = {found['map'] for found in bundle['floors']}
        sources = set()
        for key in own:
            sources |= {source for source in incoming.get(key, ()) if source not in own}
        if sources and all(source in floors for source in sources):
            bundle['floors'] = [dict(floors[source], number=0) for source in sorted(sources)] + bundle['floors']


def copies(result):
    warps = json.loads((JSON / 'warp.json').read_text(encoding='utf-8'))
    links = {}
    for source, rows in warps.items():
        for row in rows:
            dest = row.get('dest') or {}
            params = dest.get('Params') or []
            if dest.get('Header') == 'map' and params:
                links.setdefault(int(source), set()).add(int(params[0]))
                links.setdefault(int(params[0]), set()).add(int(source))
    split = []
    for bundle in result:
        own = {found['map']: found for found in bundle['floors']}
        seen, parts = set(), []
        for key in sorted(own):
            if key in seen:
                continue
            part, stack = [], [key]
            seen.add(key)
            while stack:
                at = stack.pop()
                part.append(own[at])
                for dest in links.get(at, ()):
                    if dest in own and dest not in seen:
                        seen.add(dest)
                        stack.append(dest)
            part.sort(key=lambda found: (found['number'], found['map']))
            parts.append(part)
        shapes = {tuple(found['number'] for found in part) for part in parts}
        if len(parts) > 1 and len(shapes) == 1:
            for index, part in enumerate(parts, 1):
                split.append({'name': f"{bundle['name']}-{index}", 'floors': part})
        else:
            split.append(bundle)
    return split


def bundles():
    mobs = model(JSON / 'mob.json')
    maps = model(JSON / 'map.json')
    spawns = json.loads((JSON / 'mob_spawn.json').read_text(encoding='utf-8'))
    admitted = admits()
    series = {}
    for key, rows in spawns.items():
        if key not in maps or hunting(maps[key].get('option')) is False or admitted(int(key)) is False:
            continue
        found = floor(key, rows, mobs, maps)
        if found is None:
            continue
        match = SERIES.match(found['name'])
        name = (match.group(1) + match.group(3)) if match else found['name']
        found['number'] = int(match.group(2)) if match else 0
        series.setdefault(name, []).append(found)

    result = []
    for name, floors in series.items():
        floors.sort(key=lambda found: (found['number'], found['map']))
        result.append({'name': name, 'floors': floors})
    result = copies(result)
    passages(result)
    for bundle in result:
        bundle['rank'] = bundle['floors'][0]['rank']
    result.sort(key=lambda bundle: (bundle['rank'], bundle['floors'][0]['map']))

    used = set()
    for rows in spawns.values():
        for row in rows:
            mob = mobs.get(str(row['mob']))
            if mob is not None and not mob.get('invincible') and row.get('count', 0) > 0:
                used.add(row['mob'])
    used = sorted(used)
    table_drops = json.loads((JSON / 'drop.json').read_text(encoding='utf-8'))
    items = {item['id']: item for item in model(JSON / 'item.json').values()}
    spells = {spell['id']: spell for spell in model(JSON / 'spell.json').values()}
    rezens = {}
    for rows in spawns.values():
        for row in rows:
            rezen = milliseconds(row.get('rezen'))
            if rezen > 0:
                rezens[row['mob']] = min(rezens.get(row['mob'], rezen), rezen)
    casts = skills()
    table = {}
    for id in used:
        mob = mobs[str(id)]
        table[id] = {
            'id': id,
            'name': mob['name'],
            'hp': mob.get('hp', 0),
            'exp': mob.get('exp', 0),
            'damage': mob['damage']['max'],
            'least': mob['damage']['min'],
            'speed': milliseconds(mob.get('speed')),
            'defense': mob.get('defense', 0),
            'attack': mob.get('attack_type', 'NONE'),
            'size': mob.get('size', 'SMALL'),
            'resists': {key: value for key, value in (mob.get('resist') or {}).items()},
            'loot': loot(table_drops.get(mob.get('drop') or '', {}), items),
            'drops': drops(table_drops.get(mob.get('drop') or '', {}), items),
            'rezen': rezens.get(id, 0),
        }
        if mob.get('spell_resist'):
            table[id]['spell_resists'] = {spells[int(key)]['name']: value for key, value in mob['spell_resist'].items()}
        table[id].update(casts.get(id, {}))
    return result, table


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', default=str(OUTPUT))
    args = parser.parse_args()

    found, table = bundles()
    lines = ['return {', '    bundles = {']
    for bundle in found:
        lines.append(f'        {lua_value(bundle)},')
    lines.append('    },')
    lines.append('    mobs    = {')
    for id in sorted(table):
        lines.append(f'        [{id}] = {lua_value(table[id])},')
    lines.append('    },')
    lines.append('}')
    Path(args.output).write_text('\n'.join(lines) + '\n', encoding='utf-8', newline='\n')
    print(f'bundles={len(found)} floors={sum(len(bundle["floors"]) for bundle in found)}')


if __name__ == '__main__':
    main()
