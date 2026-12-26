from pathlib import Path

import lupa

SCRIPT = Path(__file__).resolve().parents[2] / 'server' / 'game' / 'scripts' / 'lib' / 'castle.lua'
HARNESS = '''
return function(source, path)
    local names = setmetatable({}, { __index = function(_, key) return key end })
    local env   = setmetatable({ DIVINE_BEAST = names, castle = function() return nil end }, { __index = _G })
    local rules = assert(load(source, path, 't', env))()
    local guest = { clan = function() return nil end }
    return function(id)
        local model = { id = function() return id end, siege_castle = function() return nil end }
        return rules.occupyable(guest, { model = function() return model end })
    end
end
'''


def admits():
    load = lupa.LuaRuntime().execute(HARNESS)
    return load(SCRIPT.read_text(encoding='utf-8'), str(SCRIPT))
