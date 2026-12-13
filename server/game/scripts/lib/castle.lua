-- Sinsoo castle ownership, entry matrix, occupancy, and siege PK helpers.
local M = {}

M.WEAPON_ID_BY_DIVINE_BEAST = {
    [DIVINE_BEAST.VERMILION_BIRD] = 230,
    [DIVINE_BEAST.BLACK_TORTOISE] = 229,
    [DIVINE_BEAST.AZURE_DRAGON] = 232,
    [DIVINE_BEAST.WHITE_TIGER] = 231,
}

M.CLOTHES_ID_BY_DIVINE_BEAST = {
    [DIVINE_BEAST.VERMILION_BIRD] = 70001,
    [DIVINE_BEAST.BLACK_TORTOISE] = 70002,
    [DIVINE_BEAST.AZURE_DRAGON] = 70003,
    [DIVINE_BEAST.WHITE_TIGER] = 70004,
}

M.ALL_CLOTHES_IDS = { 70001, 70002, 70003, 70004 }

M.TOTEM_BY_DIVINE_BEAST = {
    [DIVINE_BEAST.VERMILION_BIRD] = '주작',
    [DIVINE_BEAST.BLACK_TORTOISE] = '현무',
    [DIVINE_BEAST.AZURE_DRAGON] = '청룡',
    [DIVINE_BEAST.WHITE_TIGER] = '백호',
}

M.MAP_IDS_BY_TOTEM = {
    ['주작'] = {
        entrance = 10609,
        eye = 2001,
        heart = 2000,
        castle = 2002,
        sewer = 2220,
        palgwae = 10611,
        palgwae_alt = 2242,
        sewer_floors = { 2221, 2222, 2223, 2224, 2225, 2226, 2227, 2228, 2229 },
    },
    ['현무'] = {
        entrance = 10725,
        eye = 2004,
        heart = 2003,
        castle = 2005,
        sewer = 2230,
        palgwae = 10727,
        palgwae_alt = 2243,
        sewer_floors = { 2231, 2232, 2233, 2234, 2235, 2236, 2237, 2238, 2239 },
    },
    ['청룡'] = {
        entrance = 10783,
        eye = 1998,
        heart = 1997,
        castle = 1999,
        sewer = 2210,
        palgwae = 10785,
        palgwae_alt = 2241,
        sewer_floors = { 2211, 2212, 2213, 2214, 2215, 2216, 2217, 2218, 2219 },
    },
    ['백호'] = {
        entrance = 10667,
        eye = 2042,
        heart = 2041,
        castle = 2044,
        sewer = 2200,
        palgwae = 10669,
        palgwae_alt = 2240,
        sewer_floors = { 2201, 2202, 2203, 2204, 2205, 2206, 2207, 2208, 2209 },
    },
}


local DIVINE_BEAST_BY_TOTEM = {
    ['주작'] = DIVINE_BEAST.VERMILION_BIRD,
    ['현무'] = DIVINE_BEAST.BLACK_TORTOISE,
    ['청룡'] = DIVINE_BEAST.AZURE_DRAGON,
    ['백호'] = DIVINE_BEAST.WHITE_TIGER,
}

local ENTRANCE_FEE = 200000
local ENTRANCE_FEE_TO_OWNER = 150000

local function zone_of(name)
    if name:find('의눈', 1, true) then
        return 'eye'
    elseif name:find('지하수로', 1, true) then
        return 'sewer'
    elseif name:find('팔괘', 1, true) then
        return 'palgwae'
    elseif name:find('의심장', 1, true) then
        return 'heart'
    end
    return nil
end

function M.totem_of_map(map)
    if map == nil then
        return nil, nil
    end

    local name = map:model():name()
    local divine = map:model():siege_castle()
    for prefix, beast in pairs(DIVINE_BEAST_BY_TOTEM) do
        if name:sub(1, #prefix) == prefix then
            if divine == nil then
                divine = beast
            end
            return prefix, divine
        end
    end
    return nil, divine
end

function M.map_siege_castle(me)
    local map = me:map()
    if map == nil then
        return false
    end
    local option = map:model():option()
    return (option & MAP_OPTION.SIEGE_CASTLE) == MAP_OPTION.SIEGE_CASTLE
end

function M.map_pk_enabled(me)
    local map = me:map()
    if map == nil then
        return false
    end
    local model = map:model()
    local option = model:option()
    if (option & MAP_OPTION.ENABLE_PK) == MAP_OPTION.ENABLE_PK then
        return true
    end

    -- Siege maps: PK only while that divine beast's siege is active.
    -- Use siege_active() (sync) — never castle(), which can yield and break attack flow.
    if (option & MAP_OPTION.SIEGE_CASTLE) ~= MAP_OPTION.SIEGE_CASTLE then
        return false
    end

    local divine_beast = model:siege_castle()
    if divine_beast == nil then
        return false
    end

    return siege_active(divine_beast)
end

function M.is_friendly_clan(me, you)
    if me == nil or you == nil then
        return false
    end
    if not me:is(OBJECT_TYPE.CHARACTER) or not you:is(OBJECT_TYPE.CHARACTER) then
        return false
    end

    local my_clan = me:clan()
    local your_clan = you:clan()
    if my_clan == nil or your_clan == nil then
        return false
    end

    if my_clan:id() == your_clan:id() then
        return true
    end

    return my_clan:is_allied(your_clan)
end

function M.blocks_siege_friendly_fire(me, you)
    local attacker = me
    if me ~= nil and me:is(OBJECT_TYPE.MOB) and me:owner() ~= nil then
        attacker = me:owner()
    end
    return M.map_siege_castle(me) and M.is_friendly_clan(attacker, you)
end

local function is_owner_or_ally(me, owner_clan_id)
    if owner_clan_id == nil then
        return false, false
    end

    local clan = me:clan()
    if clan == nil then
        return false, false
    end

    local is_owner = clan:id() == owner_clan_id
    local is_ally = clan:is_allied(owner_clan_id)
    return is_owner, is_ally
end

function M.occupyable(me, map)
    if me == nil or map == nil then
        return false
    end

    local name = map:model():name()
    local zone = zone_of(name)
    if zone == nil then
        return true
    end

    local _, divine_beast = M.totem_of_map(map)
    local castle_obj = divine_beast ~= nil and castle(divine_beast) or nil
    if zone == 'heart' and castle_obj ~= nil and castle_obj:siege_active() then
        return true
    end

    local owner_clan_id = castle_obj and castle_obj:owner_clan() or nil
    local is_owner, is_ally = is_owner_or_ally(me, owner_clan_id)
    if not is_owner and not is_ally then
        return false
    end

    if (zone == 'sewer' or zone == 'palgwae') and is_owner and me:level() < 99 then
        return false
    end

    return true
end

function M.evict_to_entrance(me, totem)
    if me == nil or totem == nil then
        return
    end

    local ids = M.MAP_IDS_BY_TOTEM[totem]
    local dest = ids and id2map(ids.entrance) or nil
    if dest == nil then
        return
    end

    me:message(text('SCRIPT_LIB_CASTLE_3D9D4E41'), MESSAGE_TYPE.NOTIFY)
    me:map(dest, math.random(44, 49), math.random(84, 90))
end

function M.evict(me)
    if me == nil then
        return
    end
    -- Login calls map() before characters.insert / clan attach. Evicting here
    -- would hop the character off the login thread and kick owners (no clan yet).
    if name2ch(me:name()) == nil then
        return
    end

    local map = me:map()
    if map == nil then
        return
    end
    if M.occupyable(me, map) then
        return
    end

    local totem = select(1, M.totem_of_map(map))
    if totem == nil then
        return
    end
    M.evict_to_entrance(me, totem)
end

function M.evict_castle_maps(totem)
    local maps = {}
    local ids = M.MAP_IDS_BY_TOTEM[totem]
    if ids == nil then
        return
    end
    for _, key in ipairs({ 'eye', 'heart', 'sewer', 'palgwae', 'palgwae_alt' }) do
        local map = id2map(ids[key])
        if map ~= nil then
            table.insert(maps, map)
        end
    end
    for _, floor_id in ipairs(ids.sewer_floors) do
        local sewer_floor = id2map(floor_id)
        if sewer_floor ~= nil then
            table.insert(maps, sewer_floor)
        end
    end

    for _, map in ipairs(maps) do
        local objs = map:objects(OBJECT_TYPE.CHARACTER)
        for _, ch in pairs(objs) do
            M.evict(ch)
        end
    end
end

function M.enter_castle(me, npc_obj, totem_name_kr, divine_beast)
    local clan = me:clan()
    if clan == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_46771512'))
        return true
    end
    if me:state() == STATE.GHOST then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_6F88E017'))
        return true
    end

    local castle_name = id2map(M.MAP_IDS_BY_TOTEM[totem_name_kr].castle):name()
    local castle_obj = castle(divine_beast)
    local siege_active = castle_obj and castle_obj:siege_active()

    if siege_active then
        local map_entrance = id2map((M.MAP_IDS_BY_TOTEM[totem_name_kr] or {}).entrance)
        if map_entrance == nil then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_89561184'))
            return true
        end
        me:map(map_entrance, math.random(14, 97), math.random(206, 240))
    else
        local owner_clan_id = castle_obj and castle_obj:owner_clan()
        if owner_clan_id == nil then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_84DACA4D'))
            return true
        end

        local owner_clan = id2clan(owner_clan_id)
        if owner_clan == nil then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_84DACA4D'))
            return true
        end
        local owner_name = owner_clan:name()
        local map_eye = id2map((M.MAP_IDS_BY_TOTEM[totem_name_kr] or {}).eye)
        if map_eye == nil then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_89561184'))
            return true
        end

        if clan:id() == owner_clan_id then
            me:map(map_eye, math.random(12, 16), math.random(22, 31))
        elseif clan:is_allied(owner_clan_id) then
            local button = me:dialog(npc_obj,
                text('SCRIPT_LIB_CASTLE_749B2F87', owner_name, castle_name), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return true
            end
            -- The dialog waits for the player, so the siege or the owner may have changed meanwhile.
            if castle_obj:siege_active() or castle_obj:owner_clan() ~= owner_clan_id or clan:is_allied(owner_clan_id) == false then
                me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_52F17220'))
                return true
            end
            me:map(map_eye, math.random(12, 16), math.random(22, 25))
        else
            local button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_B0DE6B04'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return true
            end

            local selected = me:pursuit(npc_obj,
                text('SCRIPT_LIB_CASTLE_7316D917', castle_name, owner_name), { text('SCRIPT_LIB_CASTLE_B9B3D0D7'), text('SCRIPT_LIB_CASTLE_11102D9C') })
            if selected ~= 1 then
                return true
            end

            if me:money() < ENTRANCE_FEE then
                me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_501721D5'))
                return true
            end

            local map_inner = id2map((M.MAP_IDS_BY_TOTEM[totem_name_kr] or {}).castle)
            if map_inner == nil then
                me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_89561184'))
                return true
            end

            if castle_obj:siege_active() or castle_obj:owner_clan() ~= owner_clan_id then
                me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_52F17220'))
                return true
            end

            me:map(map_inner, math.random(74, 84), math.random(117, 130),
                { clan_fee = { clan = owner_clan, money = ENTRANCE_FEE, clan_money = ENTRANCE_FEE_TO_OWNER } })
        end
    end
    return true
end

local function remove_all_by_name(ch, item_name)
    local removed = false

    for parts, item in pairs(ch:equipments()) do
        if item:model():named(item_name) then
            local taken = ch:equipment_off(parts, false)
            if taken ~= nil then
                taken:destroy()
                removed = true
            end
        end
    end

    for _, item in pairs(ch:items(item_name)) do
        if ch:rmitem(item, item:count(), ITEM_DELETE_TYPE.REMOVED) then
            removed = true
        end
    end

    for _, item in pairs(ch:stored_item()) do
        if item:model():named(item_name) then
            local taken = ch:retrieve_item(item, item:count(), false)
            if taken ~= nil then
                taken:destroy()
                removed = true
            end
        end
    end

    return removed
end

function M.has_item_named(ch, item_name)
    if #ch:items(item_name) > 0 then
        return true
    end
    for _, item in pairs(ch:equipments()) do
        if item:model():named(item_name) then
            return true
        end
    end
    return false
end

function M.has_item_id(ch, item_id)
    local model = id2item(item_id)
    if model == nil then
        return false
    end
    return M.has_item_named(ch, model:name())
end

function M.strip(ch, divine_beast)
    -- The owner is unknown here (cross server, or the castle failed to load), and a strip cannot be undone.
    local castle_obj = castle(divine_beast)
    if castle_obj == nil then
        return
    end

    local owner_clan_id = castle_obj:owner_clan()
    local clan = ch:clan()
    local clan_id = clan and clan:id() or nil
    local owns_castle = owner_clan_id ~= nil and clan_id == owner_clan_id
    if owns_castle then
        return
    end

    local weapon_id = M.WEAPON_ID_BY_DIVINE_BEAST[divine_beast]
    local weapon_model = weapon_id and id2item(weapon_id) or nil
    if weapon_model ~= nil and remove_all_by_name(ch, weapon_model:name()) then
        ch:message(text('SCRIPT_LIB_CASTLE_6AA3A6B2', weapon_model:name()))
    end

    local clothes_id = M.CLOTHES_ID_BY_DIVINE_BEAST[divine_beast]
    local clothes_model = clothes_id and id2item(clothes_id) or nil
    if clothes_model ~= nil and remove_all_by_name(ch, clothes_model:name()) then
        ch:message(text('SCRIPT_LIB_CASTLE_6AA3A6B2', clothes_model:name()))
    end
end

function M.strip_all(ch)
    for divine_beast, _ in pairs(M.WEAPON_ID_BY_DIVINE_BEAST) do
        M.strip(ch, divine_beast)
    end
end

return M
