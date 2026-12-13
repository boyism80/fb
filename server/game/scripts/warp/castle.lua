-- Castle (신수성) dest=script warps. Trash @script parity + intended siege blocks.
local castle_lib = require('lib.castle')

local HEAD_TO_EYE = {
    [10786] = { map = 1998, x1 = 4, x2 = 8, y = 2 },
    [10612] = { map = 2001, x1 = 4, x2 = 8, y = 2 },
    [10728] = { map = 2004, x1 = 4, x2 = 8, y = 2 },
    [10670] = { map = 2042, x1 = 4, x2 = 8, y = 2 },
}

local EYE_TO_HEAD = {
    [1998] = { map = 10786, x1 = 34, x2 = 37, y = 3 },
    [2001] = { map = 10612, x1 = 34, x2 = 37, y = 3 },
    [2004] = { map = 10728, x1 = 34, x2 = 37, y = 3 },
    [2042] = { map = 10670, x1 = 34, x2 = 37, y = 3 },
}

local HEART_DENEY = {
    [2000] = { map = 10612, x1 = 3, x2 = 5, y = 4 },
    [2003] = { map = 10728, x1 = 3, x2 = 5, y = 4 },
    [1997] = { map = 10786, x1 = 3, x2 = 5, y = 4 },
    [2041] = { map = 10670, x1 = 3, x2 = 5, y = 4 },
}

local HEART_OUT = {
    [2000] = { map = 2002, x1 = 72, x2 = 75, y = 50 },
    [2003] = { map = 2005, x1 = 72, x2 = 75, y = 50 },
    [1997] = { map = 1999, x1 = 72, x2 = 75, y = 50 },
    [2041] = { map = 2044, x1 = 72, x2 = 75, y = 50 },
}

local SEWER_IN = {
    [2000] = { map = 25266, x1 = 1, x2 = 3, y = 12 },
    [2003] = { map = 2230, x1 = 1, x2 = 3, y = 12 },
    [1997] = { map = 2210, x1 = 1, x2 = 3, y = 12 },
    [2041] = { map = 2200, x1 = 1, x2 = 3, y = 12 },
}

local SEWER_OUT = {
    [25266] = { map = 2000, x1 = 19, x2 = 21, y = 6 },
    [2230] = { map = 2003, x1 = 19, x2 = 21, y = 6 },
    [2210] = { map = 1997, x1 = 19, x2 = 21, y = 6 },
    [2200] = { map = 2041, x1 = 19, x2 = 21, y = 6 },
}

local PALGWAE = {
    [2002] = { map = 10611, x1 = 16, x2 = 17, y = 29 },
    [2005] = { map = 10727, x1 = 16, x2 = 17, y = 29 },
    [1999] = { map = 10785, x1 = 16, x2 = 17, y = 29 },
    [2044] = { map = 10669, x1 = 16, x2 = 17, y = 29 },
}

local FORGE = {
    [2002] = { map = 10605, x1 = 9, x2 = 10, y = 17 },
    [2005] = { map = 10721, x1 = 9, x2 = 10, y = 17 },
    [1999] = { map = 10779, x1 = 9, x2 = 10, y = 17 },
    [2044] = { map = 10663, x1 = 9, x2 = 10, y = 17 },
}

local function warp_by_table(me, table)
    local map = me:map()
    if map == nil then
        return
    end
    local rule = table[map:model():id()]
    if rule == nil then
        return
    end
    local dest = id2map(rule.map)
    if dest == nil then
        return
    end
    me:map(dest, math.random(rule.x1, rule.x2), rule.y)
end

local function siege_active_on(me)
    local map = me:map()
    if map == nil then
        return false
    end
    local _, divine_beast = castle_lib.totem_of_map(map)
    if divine_beast == nil then
        return false
    end
    local castle_obj = castle(divine_beast)
    return castle_obj ~= nil and castle_obj:siege_active()
end

local function block_if_siege(me, message)
    if not siege_active_on(me) then
        return false
    end

    me:message(message or text('SCRIPT_WARP_CASTLE_479989C0'), MESSAGE_TYPE.NOTIFY)
    local map = me:map()
    local x, y = me:position()
    me:map(map, x, y + 2)
    return true
end

local function owner_or_ally(me)
    local map = me:map()
    local _, divine_beast = castle_lib.totem_of_map(map)
    if divine_beast == nil then
        return false, false
    end
    local castle_obj = castle(divine_beast)
    local owner_clan_id = castle_obj and castle_obj:owner_clan() or nil
    local clan = me:clan()
    if owner_clan_id == nil or clan == nil then
        return false, false
    end
    return clan:id() == owner_clan_id, clan:is_allied(owner_clan_id)
end

return {
    on_head_to_eye = function(me)
        if block_if_siege(me) then
            return
        end
        warp_by_table(me, HEAD_TO_EYE)
    end,

    on_eye_to_head = function(me)
        if block_if_siege(me) then
            return
        end
        warp_by_table(me, EYE_TO_HEAD)
    end,

    on_heart_deney = function(me)
        if block_if_siege(me, text('SCRIPT_WARP_CASTLE_95BA95FF')) then
            return
        end
        warp_by_table(me, HEART_DENEY)
    end,

    on_heart_out = function(me)
        warp_by_table(me, HEART_OUT)
    end,

    on_sewer_in = function(me)
        if block_if_siege(me, text('SCRIPT_WARP_CASTLE_7E75C3DE')) then
            return
        end

        local is_owner, is_ally = owner_or_ally(me)
        if is_ally then
            local npc = id2npc(625)
            local map_before = me:map():model():id()
            local x_before, y_before = me:position()
            local button = me:dialog(npc, text('SCRIPT_WARP_CASTLE_E43279BD'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            local map_now = me:map()
            local x_now, y_now = me:position()
            if map_now == nil or map_now:model():id() ~= map_before or x_now ~= x_before or y_now ~= y_before then
                return
            end
            if block_if_siege(me, text('SCRIPT_WARP_CASTLE_7E75C3DE')) then
                return
            end
            local _, still_ally = owner_or_ally(me)
            if not still_ally then
                me:message(text('SCRIPT_WARP_CASTLE_30E1C8A3'), MESSAGE_TYPE.NOTIFY)
                return
            end
            warp_by_table(me, SEWER_IN)
        elseif is_owner then
            if me:level() < 99 then
                me:message(text('SCRIPT_WARP_CASTLE_587465E7'), MESSAGE_TYPE.NOTIFY)
                local map = me:map()
                local x, y = me:position()
                me:map(map, x, y + 2)
            else
                warp_by_table(me, SEWER_IN)
            end
        else
            me:message(text('SCRIPT_WARP_CASTLE_61838CE4'), MESSAGE_TYPE.NOTIFY)
            local map = me:map()
            local x, y = me:position()
            me:map(map, x, y + 2)
        end
    end,

    on_sewer_out = function(me)
        warp_by_table(me, SEWER_OUT)
    end,

    on_eight_room = function(me)
        local is_owner = owner_or_ally(me)
        if not is_owner or me:level() < 99 then
            me:message(text('SCRIPT_WARP_CASTLE_E53E1CEE'), MESSAGE_TYPE.NOTIFY)
            local map = me:map()
            local x, y = me:position()
            me:map(map, x, y + 2)
            return
        end
        warp_by_table(me, PALGWAE)
    end,

    on_palgwae = function(me)
        if block_if_siege(me, text('SCRIPT_WARP_CASTLE_835F7944')) then
            return
        end

        local map = me:map()
        local rule = PALGWAE[map and map:model():id()]
        local dest = rule and id2map(rule.map) or nil
        if dest == nil then
            return
        end
        if not castle_lib.occupyable(me, dest) then
            me:message(text('SCRIPT_WARP_CASTLE_914CA9B6'), MESSAGE_TYPE.NOTIFY)
            local x, y = me:position()
            me:map(map, x, y + 2)
            return
        end
        me:map(dest, math.random(rule.x1, rule.x2), rule.y)
    end,

    on_forge = function(me)
        if block_if_siege(me, text('SCRIPT_WARP_CASTLE_EFD61022')) then
            return
        end
        warp_by_table(me, FORGE)
    end,
}
