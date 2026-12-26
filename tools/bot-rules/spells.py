import argparse
import json
import re
from pathlib import Path

from lua import lua_value, model
from skills import skills

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / 'server' / 'game' / 'scripts'
SPELL_JSON = ROOT / 'server' / 'game' / 'json' / 'spell.json'
ITEM_JSON = ROOT / 'server' / 'game' / 'json' / 'item.json'
OUTPUT = ROOT / 'server' / 'bot' / 'config' / 'load-spells.json'
BRAIN = ROOT / 'scripts' / 'brain' / 'data' / 'spells.lua'
AI = ROOT / 'include' / 'fb' / 'game' / 'ai.h'

KEY = re.compile(r"^\s*\[(?:'(?P<name>[^']+)'|spell\.(?P<helper>divine_beast_\w*spell)\(me:divine_beast\(\),\s*(?P<beast>\d+)\))\]\s*=\s*\{\s*$")
LEVEL = re.compile(r"\['level'\]\s*=\s*(\d+)")
MATERIAL = re.compile(r"\['name'\]\s*=\s*'([^']+)',\s*\['count'\]\s*=\s*(\d+)")
GUILD = re.compile(r"npc\.basic_class\(me,\s*npc_obj,\s*CLASS\.(\w+),\s*spells\)")
LOCAL = re.compile(r"local\s+(\w+)\s*=\s*(\d+)")
FORMULA = re.compile(r"local\s+(damage|hp|mp)\s*=\s*([^\n]+)")
RANDOM = re.compile(r"math\.random\((\d+),\s*(\d+)\)")
BEAST = re.compile(r"index == (\d+) then\s*return (?:'([^']+)'|\"([^\"]+)\")")
CURE = re.compile(r"you:unbuff\('([^']+)'\)")
CURES = re.compile(r"ipairs\(spell\.(\w+)\) do\s*you:unbuff\(name\)")
CAST = re.compile(r"^\s*on_cast\s*=\s*function", re.M)
BOOST = re.compile(r"me:(\w+)\(me:\1\(\)\s*\+\s*(\d+)\)")
EXCHANGE = re.compile(r"me:exchange\(\{\s*\['money'\]\s*=\s*(\d+)\s*\},\s*\{\s*\['spell'\]\s*=\s*\{\s*[\"']([^\"']+)[\"']\s*\}\s*\}\)")
MENU = re.compile(r"me:(?:pursuit|list)\(npc,\s*\"[^\"]*\",\s*\{(.*?)\}", re.S)
OPTION = re.compile(r"[\"']([^\"']+)[\"']")
BRANCH = re.compile(r"if sel == (\d+) then")
GATE = re.compile(r"me:level\(\)\s*<\s*(\d+)")
STAT = re.compile(r"me:(\w+)\(me:\1\(\)\s*([+-])\s*(\d+)\)")
UNBUFF = re.compile(r"me:unbuff\('([^']+)'\)")
DOT = re.compile(r"maxhp\(\)\s*\*\s*(\d+)\)\s*//\s*(\d+)")
DOT_FLOOR = re.compile(r"damage\s*>\s*me:hp\(\)\s*-\s*(\d+)")
INLINE_MP = re.compile(r"spell\.\w+\([^)]*\{[^}]*\bmp\s*=\s*(\d+)")
DELAY = re.compile(r"local\s+delay\s*=\s*([^\n]+)")
WEAPON_TABLE = re.compile(r"local\s+WEAPON_DELAY_(REDUCTION|PERCENT)\s*=\s*\{(.*?)\}", re.S)
WEAPON_ENTRY = re.compile(r"\[(\d+)\]\s*=\s*(\d+)")
HANDLER = Path(__file__).resolve().parents[2] / 'include' / 'fb' / 'handler.h'
SPELL_HANDLER = Path(__file__).resolve().parents[2] / 'include' / 'fb' / 'game' / 'handler' / 'protocol' / 'spell_cast.h'
ACCEPTOR = Path(__file__).resolve().parents[2] / 'include' / 'fb' / 'acceptor.h'
INTERACTION = SCRIPTS / 'lib' / 'interaction.lua'
ATTACK = SCRIPTS / 'interaction.lua'
TIMERS = ROOT / 'server' / 'game' / 'src' / 'server' / 'server.init.cpp'
LIFE = ROOT / 'server' / 'game' / 'src' / 'object' / 'life.cpp'


def section(text, begin, end):
    if begin not in text:
        return ''
    body = text.split(begin, 1)[1]
    return body.split(end, 1)[0] if end in body else body


def modifiers(text):
    body = section(text, 'on_buff = function', 'on_unbuff')
    stats = {}
    for stat, sign, value in STAT.findall(body):
        stats.setdefault(stat, int(value) if sign == '+' else -int(value))
    return stats


def rules():
    handler = HANDLER.read_text(encoding='utf-8')
    duration = int(re.search(r"DurationMs\s*=\s*(\d+)", handler).group(1))
    limit = int(re.search(r"Limit\s*=\s*(\d+)", handler).group(1))
    own = re.search(r"protocol<[^,<>]+,\s*game_reqs::spell_cast<V>\s*,\s*(\d+)\s*,\s*(\d+)", SPELL_HANDLER.read_text(encoding='utf-8'))
    if own is not None:
        duration, limit = int(own.group(1)), int(own.group(2))
    tps = re.search(r"MAX_TPS\s*=\s*(\d+)", ACCEPTOR.read_text(encoding='utf-8'))
    interaction = INTERACTION.read_text(encoding='utf-8')
    multipliers = {name: int(value) for name, value in re.findall(r"me:isbuff\('([^']+)'\) then\s*rate = rate \* (\d+)", interaction)}
    splashes = {}
    for name, block in re.findall(r"if me:isbuff\('([^']+)'\) then\s*local points = \{\}(.*?)\n        end\n", ATTACK.read_text(encoding='utf-8'), re.S):
        rate = re.search(r"(?:lib\.damage\(me, obj,|strike\(me, obj, '\w+',)\s*([\d.]+)", block)
        if rate is not None:
            first = re.split(r"\n\s*else", block, maxsplit=1)[0]
            splashes[name] = {'rate': float(rate.group(1)), 'sides': first.count('table.insert(points')}
    echoes = re.findall(r"me:isbuff\('([^']+)'\) and not additional_attack", ATTACK.read_text(encoding='utf-8'))
    back = re.search(r"target\.direction\(\) == this->direction\(\)\)\s*rate \*= ([\d.]+)f", LIFE.read_text(encoding='utf-8'))
    tick = re.search(r"buff_timer>\((\d+)s\)", TIMERS.read_text(encoding='utf-8'))
    return {'cast_rate': limit * 1000 / duration,
            'multipliers': multipliers,
            'splashes': splashes,
            'echoes': echoes,
            'buff_tick': int(tick.group(1)),
            'back_attack': float(back.group(1)),
            'socket_tps': int(tps.group(1))}




def divine_beast_names():
    text = (SCRIPTS / 'lib' / 'spell.lua').read_text(encoding='utf-8')
    names = {}
    for helper in re.findall(r"function M\.(divine_beast_\w*spell)\(", text):
        body = text.split(f'function M.{helper}(', 1)[1].split('function M.', 1)[0]
        for index, single, double in BEAST.findall(body):
            names.setdefault(helper, {}).setdefault(int(index), []).append(single or double)
    return names


def guilds(beasts):
    result = {}
    for path in sorted((SCRIPTS / 'npc').glob('*.lua')):
        text = path.read_text(encoding='utf-8')
        found = GUILD.search(text)
        if found is None:
            continue

        spells = []
        current = None
        for line in text.split('local spells = {', 1)[1].splitlines()[1:]:
            if line.rstrip() == '        }':
                break

            key = KEY.match(line)
            if key:
                if key.group('name'):
                    current = {'names': [key.group('name')]}
                else:
                    current = {'names': beasts[key.group('helper')][int(key.group('beast'))]}
                spells.append(current)
                continue

            if current is None:
                continue

            level = LEVEL.search(line)
            if level:
                current['level'] = int(level.group(1))

            materials = MATERIAL.findall(line)
            if materials:
                current['money'] = sum(int(count) for name, count in materials if name == '금전')
                current['materials'] = [{'name': name, 'count': int(count)} for name, count in materials if name != '금전']

        result[found.group(1)] = {'npc': int(path.stem), 'spells': sorted(spells, key=lambda x: x['level'])}
    return result


def cures(text):
    listed = CURES.search(text)
    if listed is None:
        return CURE.findall(text)
    library = (SCRIPTS / 'lib' / 'spell.lua').read_text(encoding='utf-8')
    return re.findall(r"'([^']+)'", section(library, f'M.{listed.group(1)} = {{', '}'))


def formulas(text):
    result = {}
    for key, expression in FORMULA.findall(text):
        expression = expression.split('--', 1)[0].strip()
        if key in result or re.fullmatch(r"\d+", expression):
            continue
        expression = RANDOM.sub(lambda m: f"(({m.group(1)} + {m.group(2)}) / 2)", expression)
        expression = expression.replace('me:hp()', 'me.hp').replace('me:mp()', 'me.mp')
        if re.search(r"[:\[]|\bme:\w", expression):
            continue
        result[key] = expression
    return result


def weapon_names():
    table = model(ITEM_JSON)
    return {int(item['id']): item['name'] for item in table.values() if isinstance(item, dict) and 'id' in item}


def cooldown(text, weapons):
    found = DELAY.search(text)
    if found is None:
        return None
    base = found.group(1).split('--', 1)[0].strip().replace('me:maxmp()', 'me.max_mp')
    if re.search(r"[:\[]|\bme:\w", base):
        return None
    table = WEAPON_TABLE.search(text)
    if table is None:
        return int(base) if re.fullmatch(r"\d+", base) else base
    entries = ', '.join(f'["{weapons[int(model)]}"] = {amount}'
                        for model, amount in WEAPON_ENTRY.findall(table.group(2)) if int(model) in weapons)
    off = f'(({{ {entries} }})[me.weapon] or 0)'
    if table.group(1) == 'PERCENT':
        return f'({base}) - ({base}) * {off} // 100'
    return f'({base}) - {off}'


def effect(text, weapons):
    values = {key: int(value) for key, value in LOCAL.findall(text)}
    info = {'mp': values.get('mp', 0)}
    inline = INLINE_MP.search(text)
    if 'mp' not in values and inline is not None:
        info['mp'] = int(inline.group(1))
    found = formulas(text)
    delay = cooldown(text, weapons)
    if isinstance(delay, str):
        found['delay'] = delay
    elif delay is not None:
        info['delay'] = delay
    if found:
        info['formula'] = found
    lifted = cures(text)
    if CAST.search(text) is None:
        info['role'] = 'NONE'
    elif 'spell.heal(' in text or 'spell.heal_group(' in text:
        info['role'] = 'HEAL'
        info['hp'] = values.get('hp', 0)
        info['self'] = 'spell.heal(me, me' in text
        info['group'] = 'spell.heal_group(' in text
    elif 'spell.damage_near_target' in text or 'spell.damage_near(' in text or 'spell.damage_area(' in text:
        info['role'] = 'AREA'
        info['damage'] = values.get('damage', 0)
    elif 'spell.damage(' in text:
        info['role'] = 'ATTACK'
        info['damage'] = values.get('damage', 0)
        if 'me:front(' in text:
            info['front'] = True
        if 'hp_cost' in values and 'me:hp(me:hp() - hp_cost)' in text:
            info['hp_spend'] = values['hp_cost']
        if re.search(r"if\s+you:maxhp\(\)\s*>\s*damage\s+then", text):
            info['limit'] = values.get('damage', 0)
        scale = re.search(r"local\s+damage\s*=\s*math\.floor\(me:mp\(\)\s*\*\s*([\d.]+)\)", text)
        if scale is not None:
            info['damage_mp'] = float(scale.group(1))
        if re.search(r"local\s+mp\s*=\s*me:mp\(\)\s*$", text, re.M):
            info['drain'] = True
    elif 'spell.attack_cast' in text:
        info['role'] = 'STRIKE'
        cost = re.search(r"local\s+hp\s*=\s*me:hp\(\)\s*(?:\*\s*(\d+)\s*)?(?://\s*(\d+)|-\s*(\d+))?", text)
        if cost is not None:
            if cost.group(3):
                info['hp_cost'] = 1.0
            else:
                info['hp_cost'] = int(cost.group(1) or 1) / int(cost.group(2) or 1)
        scale = re.search(r"local\s+damage\s*=\s*me:hp\(\)\s*(?:\*\s*(\d+))?", text)
        if scale is not None:
            info['damage_hp'] = int(scale.group(1) or 1)
        drain = re.search(r"local\s+mp\s*=\s*math\.max\(me:mp\(\),\s*(\d+)\)", text)
        if drain is not None:
            info['mp'] = int(drain.group(1))
            info['drain'] = True
        if re.search(r"local\s+damage\s*=\s*me:hp\(\)[^\n]*\+\s*me:mp\(\)", text):
            info['damage_mp'] = 1
    elif 'spell.weapon_damage' in text:
        info['role'] = 'ENCHANT'
        info['damage'] = values.get('dam', 0)
    elif 'spell.debuff_cast' in text or 'spell.mob_debuff' in text:
        info['role'] = 'DEBUFF'
        info['buff_time'] = values.get('buff_time', 0)
        info['stats'] = modifiers(text)
        info['paralysis'] = 'paralysis(true)' in text
        info['blind'] = 'CROWD_CONTROL.SIGHT' in text
        info['resists'] = re.findall(r"RESIST\.(\w+)", text)
        dot = DOT.search(text)
        if dot is not None:
            info['dot'] = int(dot.group(1)) / int(dot.group(2))
            floor = DOT_FLOOR.search(text)
            if floor is not None:
                info['dot_floor'] = int(floor.group(1))
    elif lifted:
        info['role'] = 'CURE'
        info['cures'] = lifted
    elif 'you:buffs' in text:
        info['role'] = 'DISPEL'
    elif 'spell.disguise' in text:
        info['role'] = 'DISGUISE'
    elif 'you:title' in text:
        info['role'] = 'INSPECT'
    elif 'me:attack(' in text:
        info['role'] = 'AMBUSH'
    elif 'oblivion' in text:
        info['role'] = 'ESCAPE'
    elif 'you:target(me)' in text:
        info['role'] = 'TAUNT'
        lock = re.search(r"TARGET_LOCK_DURATION\s*=\s*std::chrono::seconds\((\d+)\)", AI.read_text(encoding='utf-8'))
        info['buff_time'] = int(lock.group(1)) if lock else 0
    elif 'me:gain(' in text:
        info['role'] = 'LOOT'
    elif 'spell.teleport_lookup' in text:
        info['role'] = 'GOTO' if 'ch:position' in text else 'CALL'
    elif 'me:spawn_mob' in text:
        info['role'] = 'SUMMON'
    elif 'you:mp(' in text:
        info['role'] = 'TRANSFER'
    elif 'you:state' in text or 'you:revive(' in text:
        info['role'] = 'REVIVE'
    elif 'me:buff(' in text or ':buff(sp' in text:
        info['role'] = 'BUFF'
        info['buff_time'] = values.get('buff_time', 0)
        info['self'] = 'buff_cast(me, me' in text
        info['others'] = 'buff_cast(me, you' in text
        info['exclusive'] = 'me:unbuff(' in text
        info['excludes'] = sorted(set(UNBUFF.findall(text)))
        info['stats'] = modifiers(text)
        if 'me:invincible' in text:
            info['trigger'] = 'EMERGENCY'
            luck = re.search(r"math\.random\(\)\s*<\s*([\d.]+)", text)
            info['chance'] = float(luck.group(1)) if luck else 1.0
        elif 'me:mp_up' in text:
            info['trigger'] = 'MANA'
            surge = re.search(r"me:mp_up\(me:maxmp\(\)\s*//\s*(\d+)\)", text)
            if surge is not None:
                info['surge'] = 1 / int(surge.group(1))
        boosts = {stat: int(value) for stat, value in BOOST.findall(text)}
        if boosts:
            info['boost'] = boosts
    elif 'spell.boolean_random' in text and 'me:maxmp' in text:
        info['role'] = 'CHARGE'
        chance = re.search(r"local\s+percent\s*=\s*([\d.]+)", text)
        info['chance'] = float(chance.group(1)) if chance else 0.0
        wisdom = re.search(r"local\s+percent\s*=\s*[\d.]+\s*\+\s*\(\(me:int\(\)\s*/\s*(\d+)\)\s*\*\s*([\d.]+)\)", text)
        if wisdom is not None:
            info['chance_int'] = float(wisdom.group(2)) / int(wisdom.group(1))
        cost = re.search(r"me:maxmp\(\)\s*\*\s*([\d.]+)\)", text)
        info['hp_cost'] = float(cost.group(1)) if cost else 0.0
        floor = re.search(r"me:hp\(math\.max\((\d+),\s*me:hp\(\)\s*-", text)
        if floor is not None:
            info['hp_floor'] = int(floor.group(1))
    elif 'root:cardinal' in text or 'root:revive' in text or 'me:mp_down' in text:
        info['role'] = 'TRAVEL'
    elif 'broadcast(' in text or 'me:shout(' in text:
        info['role'] = 'SHOUT'
    else:
        info['role'] = 'OTHER'
    return info


def teachers():
    result = []
    for path in sorted((SCRIPTS / 'npc').glob('*.lua')):
        text = path.read_text(encoding='utf-8')
        menus = list(MENU.finditer(text))
        if not menus:
            continue

        first = OPTION.findall(menus[0].group(1))
        gate = GATE.search(text, 0, menus[0].start())
        for exchange in EXCHANGE.finditer(text):
            branches = list(BRANCH.finditer(text, 0, exchange.start()))
            if not branches:
                continue

            confirms = [menu for menu in menus if branches[-1].end() < menu.start() < exchange.start()]
            index = int(branches[-1].group(1)) - 1
            if not confirms or index >= len(first):
                continue

            result.append({'names': [exchange.group(2)],
                           'level': int(gate.group(1)) if gate else 0,
                           'money': int(exchange.group(1)),
                           'materials': [],
                           'npc': int(path.stem),
                           'picks': [first[index], OPTION.findall(confirms[-1].group(1))[0]]})
    return result


def spells(names):
    table = model(SPELL_JSON)
    weapons = weapon_names()
    result = {}
    for spell in table.values():
        if spell['name'] not in names:
            continue

        path = SCRIPTS / 'spell' / f"{spell['id']}.lua"
        info = effect(path.read_text(encoding='utf-8'), weapons) if path.exists() else {'role': 'OTHER', 'mp': 0}
        info['id'] = spell['id']
        info['type'] = spell['type']
        result[spell['name']] = info
    return result


def brain_data(catalog):
    lines = ['return {']
    lines.append(f"    cast_rate = {lua_value(catalog['rules']['cast_rate'])},")
    lines.append(f"    multipliers = {lua_value(catalog['rules']['multipliers'])},")
    lines.append(f"    back_attack = {lua_value(catalog['rules']['back_attack'])},")
    lines.append(f"    buff_tick = {lua_value(catalog['rules']['buff_tick'])},")
    lines.append(f"    splashes = {lua_value(catalog['rules']['splashes'])},")
    lines.append(f"    echoes = {lua_value(catalog['rules']['echoes'])},")
    lines.append('    spells    = {')
    for name in sorted(catalog['spells']):
        info = catalog['spells'][name]
        fields = {key: info[key] for key in ('role', 'type', 'mp', 'damage', 'hp', 'self', 'others', 'group', 'hp_cost',
                                            'hp_floor', 'damage_hp', 'damage_mp', 'drain', 'buff_time', 'boost', 'chance', 'chance_int',
                                            'excludes', 'trigger', 'surge', 'stats', 'cures', 'dot', 'dot_floor', 'paralysis', 'blind', 'resists', 'front',
                                            'hp_spend', 'limit', 'delay')
                  if key in info and info[key] not in ({}, [])}
        formula = info.get('formula', {})
        entries = [f'{key} = {lua_value(value)}' for key, value in fields.items() if key not in formula]
        for key, expression in formula.items():
            entries.append(f'{key} = function(me) return {expression} end')
        lines.append(f'        [{lua_value(name)}] = {{ ' + ', '.join(entries) + ' },')
    lines.append('    },')
    lines.append('}')
    return '\n'.join(lines) + '\n'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', default=str(OUTPUT))
    parser.add_argument('--brain', default=str(BRAIN))
    args = parser.parse_args()

    beasts = divine_beast_names()
    classes = guilds(beasts)
    taught = teachers()
    for guild in classes.values():
        guild['spells'] = sorted(guild['spells'] + taught, key=lambda x: x['level'])
    names = {name for guild in classes.values() for spell in guild['spells'] for name in spell['names']}
    names |= {hex['spell'] for acts in skills().values() for hex in acts.get('hexes', [])}
    catalog = {'classes': classes, 'spells': spells(names), 'rules': rules()}
    Path(args.output).write_text(json.dumps(catalog, ensure_ascii=False, indent=1), encoding='utf-8', newline='\n')
    Path(args.brain).write_text(brain_data(catalog), encoding='utf-8', newline='\n')
    counts = {name: len(guild['spells']) for name, guild in classes.items()}
    print(f'classes={counts} spells={len(catalog["spells"])} taught={[spell["names"][0] for spell in taught]}')


if __name__ == '__main__':
    main()
