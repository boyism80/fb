local server = require('lib.server')

local M = {}

local REPAIR_PRICE = 50
local DAMAGED_REPAIR_RATE = 5

local DRAGON_WEAPON_REPAIR_RATES = {
    [249] = 1,
    [250] = 1,
    [251] = 1,
    [252] = 1,
    [253] = 1,
    [254] = 1,
    [255] = 1,
    [256] = 1,
    [257] = 1,
    [258] = 1,
    [259] = 1,
    [260] = 1,
    [261] = 1,
    [262] = 1,
    [263] = 1,
    [264] = 1,
    [265] = 1,
    [266] = 1,
    [267] = 1,
    [268] = 1,
    [269] = 1,
    [270] = 1,
    [271] = 1,
    [272] = 1,
    [273] = 1,
    [274] = 1,
    [275] = 1,
    [276] = 1,
    [277] = 1,
    [278] = 1,
    [279] = 1,
    [280] = 1,
    [281] = 1,
    [282] = 1,
    [283] = 1,
    [284] = 1,
    [285] = DAMAGED_REPAIR_RATE,
    [286] = DAMAGED_REPAIR_RATE,
    [287] = DAMAGED_REPAIR_RATE,
    [288] = DAMAGED_REPAIR_RATE,
    [289] = DAMAGED_REPAIR_RATE,
    [290] = DAMAGED_REPAIR_RATE,
    [291] = DAMAGED_REPAIR_RATE,
    [292] = DAMAGED_REPAIR_RATE,
}

function M.is_dragon_weapon(model)
    return DRAGON_WEAPON_REPAIR_RATES[model:id()] ~= nil
end

function M.repair_price(model)
    local rate = DRAGON_WEAPON_REPAIR_RATES[model:id()]
    if rate == nil then
        return nil
    else
        return REPAIR_PRICE * rate
    end
end

function M.has_dragon_weapon(me)
    local weapon = me:weapon()
    if weapon ~= nil and M.is_dragon_weapon(weapon:model()) then
        return true
    end

    for _, item in pairs(me:items()) do
        if M.is_dragon_weapon(item:model()) then
            return true
        end
    end

    return false
end

function M.on_lair_move(me)
    if not M.has_dragon_weapon(me) then
        return
    end

    server.warp_to_return_map(me)
end

function M.on_king_kill(killer, mobs, weapon_name)
    if killer == nil or not killer:is(OBJECT_TYPE.CHARACTER) then
        return
    end
    if mobs == nil or #mobs == 0 then
        return
    end

    local map = killer:map()
    if map == nil then
        return
    end

    local characters = {}
    for _, ch in pairs(map:objects(OBJECT_TYPE.CHARACTER)) do
        table.insert(characters, ch)
    end

    if killer:mkitem(weapon_name, 1) == nil then
        local delivered = killer:send_storage_box(killer:name(), text('SCRIPT_LIB_DRAGON_WEAPON_D6DBEECD'),
            text('SCRIPT_LIB_DRAGON_WEAPON_7E278F3E', name2item(weapon_name):name()), { item = { [weapon_name] = 1 } })
        if delivered then
            killer:message(text('SCRIPT_LIB_DRAGON_WEAPON_7E278F3E', name2item(weapon_name):name()))
        else
            log(string.format('dragon_weapon: storage delivery failed name=%s weapon=%s', killer:name(), weapon_name))
            killer:message(text('SCRIPT_LIB_NPC_27BC3EB6', name2item(weapon_name):name()))
        end
    end

    local killer_oid = killer:oid()
    for _, ch in ipairs(characters) do
        if ch:oid() ~= killer_oid then
            server.warp_to_return_map(ch)
        end
    end
    server.warp_to_return_map(killer)
end

return M
