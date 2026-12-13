-- npc: 얼음돌이
local enum = require('lib.enum')

local ICE_NAME = '얼음'
local CLEAN_ICE_NAME = '깨끗한얼음'
local SMALL_ICE_NAME = '작은얼음'
local MAX_SPLIT = 10

local function run_ice_wash(me, npc)
    ::NPC_57_0001::
    local btn = me:dialog(npc, text('SCRIPT_NPC_57_1B338339'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return nil
    end
    if btn == DIALOG_RESULT.PREV then
        return DIALOG_RESULT.PREV
    end
    if not me:has_items(ICE_NAME, 1) then
        btn = me:dialog(npc, text('SCRIPT_NPC_57_FC44D03B'), { prev = true, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return nil
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_57_0001
        end
        return nil
    end
    ::NPC_57_0002::
    btn = me:dialog(npc, text('SCRIPT_NPC_57_CABC767C'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return nil
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_57_0001
    end
    local r = math.random(1, 5)
    local reward = (r == 2 or r == 4) and { ['item'] = { [CLEAN_ICE_NAME] = 1 } } or nil
    local code = me:exchange({ ['item'] = { [ICE_NAME] = 1 } },
        reward
    )
    if code == enum.exchange_result.LACK_COST then
        btn = me:dialog(npc, text('SCRIPT_NPC_57_FC44D03B'), { prev = true, next = false })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_57_0001
        end
        return nil
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        btn = me:dialog(npc, text('SCRIPT_NPC_57_F790317A', id2item(10042):name()), { prev = false, next = false })
        return nil
    end
    if reward ~= nil then
        btn = me:dialog(npc, text('SCRIPT_NPC_57_D5C2D24E'), { prev = false, next = false })
    elseif r == 1 then
        btn = me:dialog(npc, text('SCRIPT_NPC_57_51371700'), { prev = false, next = false })
    elseif r == 3 then
        btn = me:dialog(npc, text('SCRIPT_NPC_57_9E7AB2E9'), { prev = false, next = false })
    else
        btn = me:dialog(npc, text('SCRIPT_NPC_57_7865115E'), { prev = false, next = false })
    end
    if btn == DIALOG_RESULT.QUIT then
        return nil
    end
    return nil
end

local function run_ice_split(me, npc)
    if not me:has_items(ICE_NAME, 1) then
        local btn = me:dialog(npc, text('SCRIPT_NPC_57_E7E629D4'), { prev = true, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return nil
        end
        if btn == DIALOG_RESULT.PREV then
            return DIALOG_RESULT.PREV
        end
        return nil
    end
    local msg = text('SCRIPT_NPC_57_500F0E7B')
    local raw = me:input(npc, msg)
    if raw == nil then
        return nil
    end
    local num = tonumber(raw)
    if num == nil or num < 1 or num > MAX_SPLIT then
        local btn = me:dialog(npc, text('SCRIPT_NPC_57_FCD619E8'), { prev = true, next = false })
        if btn == DIALOG_RESULT.PREV then
            return DIALOG_RESULT.PREV
        end
        return nil
    end
    local code = me:exchange({ ['item'] = { [ICE_NAME] = num } },
        { ['item'] = { [SMALL_ICE_NAME] = num * 10 } }
    )
    if code == enum.exchange_result.LACK_COST then
        local btn = me:dialog(npc, text('SCRIPT_NPC_57_D1B92C16'), { prev = true, next = false })
        if btn == DIALOG_RESULT.PREV then
            return DIALOG_RESULT.PREV
        end
        return nil
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        local btn = me:dialog(npc, text('SCRIPT_NPC_57_CC043E7A'), { prev = true, next = false })
        if btn == DIALOG_RESULT.PREV then
            return DIALOG_RESULT.PREV
        end
        return nil
    end
    return nil
end

return {
    on_click = function(me, npc)
        ::NPC_57_START::
        local sel, list_btn = me:pursuit(npc, text('SCRIPT_NPC_57_4F604C01'), { text('SCRIPT_NPC_57_51ABA83B'), text('SCRIPT_NPC_57_61A43539') })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            local r = run_ice_wash(me, npc)
            if r == DIALOG_RESULT.PREV then
                goto NPC_57_START
            end
        elseif sel == 2 then
            local r = run_ice_split(me, npc)
            if r == DIALOG_RESULT.PREV then
                goto NPC_57_START
            end
        end
    end
}
