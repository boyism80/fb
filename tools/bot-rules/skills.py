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
local function attack(shape, opts)
    assert(hit == nil, 'more than one attack')
    hit = { damage = opts.damage, delay = opts.delay, wait = waited, shape = shape }
end

local lib = setmetatable({
    mob_acts          = function() return true end,
    mob_attack        = function(_, _, _, opts) attack('target', opts) end,
    mob_attack_around = function(_, _, opts) attack('around', opts) end,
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
    assert(hit ~= nil, 'no attack')
    return hit.damage, hit.delay, hit.wait, hit.shape, waited
end
'''


def cast(run, id, targeted):
    path = GAME / 'scripts' / 'spell' / f'{id}.lua'
    source = path.read_text(encoding='utf-8')
    least, delay, wait, shape, busy = run(source, str(path), targeted, False)
    damage = run(source, str(path), targeted, True)[0]
    return {'least': int(least), 'damage': int(damage), 'delay': int(delay * 1000),
            'wait': int(wait), 'busy': int(busy), 'shape': shape}


def skills():
    run = lupa.LuaRuntime(unpack_returned_tuples=True).execute(HARNESS)
    spells = model(GAME / 'json' / 'spell.json')
    links = json.loads((GAME / 'json' / 'mob_skill.json').read_text(encoding='utf-8'))
    return {int(mob): [{'id': row['spell'], 'name': spells[str(row['spell'])]['name'], 'chance': round(row['chance'] / 100, 6),
                        **cast(run, row['spell'], spells[str(row['spell'])]['type'] == 'TARGET')} for row in rows]
            for mob, rows in links.items()}
