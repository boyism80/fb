import argparse
import json
from pathlib import Path

from lua import lua_key, lua_value

ROOT = Path(__file__).resolve().parents[2]
SPELLS = ROOT / 'server' / 'bot' / 'config' / 'load-spells.json'
BRAIN = ROOT / 'scripts' / 'crew' / 'data' / 'learning.lua'
NPCS = ROOT / 'server' / 'bot' / 'json' / 'npc.json'
STRINGS = ROOT / 'server' / 'bot' / 'json' / 'string.json'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--brain', default=str(BRAIN))
    args = parser.parse_args()

    classes = json.loads(SPELLS.read_text(encoding='utf-8'))['classes']
    npcs = json.loads(NPCS.read_text(encoding='utf-8'))
    strings = json.loads(STRINGS.read_text(encoding='utf-8'))
    lines = ['return {']
    for name in sorted(classes):
        lines.append(f'    {lua_key(name)} = {{')
        for entry in classes[name]['spells']:
            row = {
                'names': entry['names'],
                'level': entry['level'],
                'money': entry['money'],
                'materials': {material['name']: material['count'] for material in entry.get('materials', [])},
            }
            if entry.get('npc') is not None:
                row['npc'] = strings[npcs[str(entry['npc'])]['name']]['ko']
                row['picks'] = entry['picks']
            lines.append(f'        {lua_value(row)},')
        lines.append('    },')
    lines.append('}')
    Path(args.brain).write_text('\n'.join(lines) + '\n', encoding='utf-8', newline='\n')
    print(f'learning: {len(classes)} classes')


if __name__ == '__main__':
    main()
