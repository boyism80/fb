import argparse
import json
from pathlib import Path

from lua import lua_value, model

ROOT = Path(__file__).resolve().parents[2]
JSON = ROOT / 'server' / 'game' / 'json'
BRAIN = ROOT / 'scripts' / 'crew' / 'data' / 'bankers.lua'
DEPOSIT_MONEY = 0x04


def holds(interaction):
    if isinstance(interaction, int):
        return interaction & DEPOSIT_MONEY == DEPOSIT_MONEY
    if isinstance(interaction, str):
        return 'DEPOSIT_MONEY' in interaction
    if isinstance(interaction, list):
        return any(holds(entry) for entry in interaction)
    return False


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--brain', default=str(BRAIN))
    args = parser.parse_args()

    spawned = {spawn['npc'] for spawns in json.loads((JSON / 'npc_spawn.json').read_text(encoding='utf-8')).values()
               for spawn in spawns}
    names = sorted({npc['name'] for npc in model(JSON / 'npc.json').values() if npc['id'] in spawned and holds(npc.get('interaction'))})
    Path(args.brain).write_text(f'return {lua_value(names)}\n', encoding='utf-8', newline='\n')
    print(f'bankers: {len(names)} npcs')


if __name__ == '__main__':
    main()
