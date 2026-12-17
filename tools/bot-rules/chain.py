import argparse
import json
import re
from pathlib import Path

from lua import model
from profiles import growth, wearable

ROOT = Path(__file__).resolve().parents[2]
JSON = ROOT / 'server' / 'game' / 'json'
SPELLS = ROOT / 'server' / 'bot' / 'config' / 'load-spells.json'
CHAIN = ROOT / 'scripts' / 'integration' / 'scenarios' / 'brain' / 'state' / 'chain.lua'
CLASSES = {'전사': 'WARRIOR', '도적': 'ROGUE', '주술사': 'MAGE', '도사': 'POET'}
BEASTS = ('주작', '백호', '현무', '청룡')
SLOTS = {'WEAPON': lambda item: sum(item['damage_small'].values()), 'ARMOR': lambda item: item['defense'],
         'HELMET': lambda item: item['defense'], 'SHIELD': lambda item: item['defense']}


def quoted(values):
    return ', '.join(f'"{value}"' for value in values)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--chain', default=str(CHAIN))
    args = parser.parse_args()

    items = {item['id']: item for item in model(JSON / 'item.json').values()}
    spawned = {spawn['npc'] for spawns in json.loads((JSON / 'npc_spawn.json').read_text(encoding='utf-8')).values()
               for spawn in spawns}
    shops = {str(sell) for npc in model(JSON / 'npc.json').values()
             if npc['id'] in spawned for sell in npc.get('sell') or []}
    sold = {entry['item'] for shop, entries in json.loads((JSON / 'sell.json').read_text(encoding='utf-8')).items()
            if shop in shops for entry in entries}
    classes = json.loads(SPELLS.read_text(encoding='utf-8'))['classes']
    path = Path(args.chain)
    lines = path.read_text(encoding='utf-8').split('\n')
    count = 0
    for index, line in enumerate(lines):
        found = re.search(r'name = "[^"]*?(\d+)", class = "([^"]+)", level = (\d+)', line)
        if found is None:
            continue
        serial, name, level = int(found.group(1)), CLASSES[found.group(2)], int(found.group(3))
        beast = serial % len(BEASTS)
        stats = {key: int(re.search(rf'\b{key} = (\d+)', line).group(1)) for key in ('str', 'int', 'dex')}
        stats.update({key: value for key, value in growth(name, level).items() if key not in stats})
        budget = int(re.search(r'money = (\d+)', line).group(1))
        spells = []
        for entry in classes[name]['spells']:
            if entry['level'] <= level and entry['money'] <= budget:
                names = entry['names']
                spells.append(names[beast] if len(names) > 1 else names[0])
        gear = {}
        for slot, value in SLOTS.items():
            choices = [items[id] for id in sold if id in items and items[id]['type'] == slot and
                       items[id]['price'] <= budget and wearable(items[id], name, level, stats)]
            if choices:
                gear[slot] = max(choices, key=lambda item: (value(item), -item['price'], item['name']))['name']
        line = re.sub(r', beast = "[^"]*"', '', line)
        line = re.sub(r'(level = \d+)', rf'\1, beast = "{BEASTS[beast]}"', line, count=1)
        line = re.sub(r'spells = \{[^}]*\}', f'spells = {{ {quoted(spells)} }}', line, count=1)
        line = re.sub(r'gear = \{[^}]*\}', 'gear = { ' + ', '.join(f'{slot} = "{gear[slot]}"' for slot in sorted(gear)) + ' }',
                      line, count=1)
        lines[index] = line
        count += 1
    path.write_text('\n'.join(lines), encoding='utf-8', newline='\n')
    print(f'chain: {count} profiles')


if __name__ == '__main__':
    main()
