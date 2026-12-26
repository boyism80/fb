import json
from pathlib import Path

import lupa

from lua import model

GAME = Path(__file__).resolve().parents[2] / 'server' / 'game'
HARNESS = '''
local any
any = setmetatable({}, {
    __index = function() return any end,
    __call  = function() return any end,
})

local high, waited, hit
local function record(kind, found)
    assert(hit == nil, 'more than one act')
    hit = { kind = kind, damage = found.damage, delay = found.delay, wait = waited, shape = found.shape, cures = found.cures, time = found.time }
end

local function attack(shape, opts)
    record('attack', { damage = opts.damage, delay = opts.delay, shape = shape })
end

local lib = setmetatable({
    mob_acts          = function() return true end,
    mob_attack        = function(_, _, _, opts) attack('target', opts) end,
    mob_attack_around = function(_, _, opts) attack('around', opts) end,
    mob_debuff        = function(_, _, _, opts) record('debuff', { delay = opts.delay, shape = 'target', time = opts.time }) end,
    mob_cleanse       = function(_, cures) record('cleanse', { cures = cures }) end,
}, { __index = function(_, key) error('unknown spell helper ' .. key) end })

local env = setmetatable({
    require      = function(name) return name == 'lib.spell' and lib or any end,
    assert_alive = function() return true end,
    sleep        = function(value) waited = waited + value end,
    math         = setmetatable({
        random = function(low, up)
            if up == nil then
                low, up = 1, low
            end
            return high and up or low
        end,
    }, { __index = math }),
}, { __index = function(_, key) return _G[key] or any end })

return function(source, path, targeted, upper)
    high, waited, hit = upper, 0, nil
    local script = assert(load(source, path, 't', env))()
    if targeted then
        script.on_cast(any, any, any)
    else
        script.on_cast(any, any)
    end
    assert(hit ~= nil, 'no act')
    return hit, waited
end
'''


def cast(run, id, targeted):
    path = GAME / 'scripts' / 'spell' / f'{id}.lua'
    source = path.read_text(encoding='utf-8')
    hit, busy = run(source, str(path), targeted, False)
    if hit['kind'] == 'cleanse':
        return 'sheds', [{'cures': [cure['debuff']], 'effect': int(cure['effect']), 'delay': 0} for cure in hit['cures'].values()]
    if hit['kind'] == 'debuff':
        return 'hexes', [{'delay': int(hit['delay'] * 1000), 'time': int(hit['time'] * 1000), 'shape': hit['shape']}]
    most, _ = run(source, str(path), targeted, True)
    return 'skills', [{'least': int(hit['damage']), 'damage': int(most['damage']), 'delay': int(hit['delay'] * 1000),
                       'wait': int(hit['wait']), 'busy': int(busy), 'shape': hit['shape']}]


def skills():
    run = lupa.LuaRuntime(unpack_returned_tuples=True).execute(HARNESS)
    spells = model(GAME / 'json' / 'spell.json')
    links = json.loads((GAME / 'json' / 'mob_skill.json').read_text(encoding='utf-8'))
    found = {}
    for mob, rows in links.items():
        for row in rows:
            spell = spells[str(row['spell'])]
            kind, acts = cast(run, row['spell'], spell['type'] == 'TARGET')
            named = {'id': row['spell'], 'name': spell['name']} if kind == 'skills' else {'spell': spell['name']} if kind == 'hexes' else {}
            found.setdefault(int(mob), {}).setdefault(kind, []).extend(
                {**named, 'chance': round(row['chance'] / 100, 6), **act} for act in acts)
    return found
