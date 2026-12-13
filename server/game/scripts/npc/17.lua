-- npc: 용상인
local enum = require('lib.enum')

local ITEM_DRAGON_SCALE = '용의비늘'
local ITEM_SURYONG_SCALE = '수룡의비늘'
local ITEM_HWARYONG_SCALE = '화룡의비늘'

local function run_dragon_location_info(me, npc)
    local btn
    ::NPC_17_0001::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_8C3971BB', id2mob(613):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_17_0002::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_EF5E07A7'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0001
    end
    ::NPC_17_0003::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_02E7FF2E'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0002
    end
    ::NPC_17_0004::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_B63EA8C2', text('MAP_NAME_22')), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0003
    end
    ::NPC_17_0005::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_2BA0091B'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0004
    end
    ::NPC_17_0006::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_CD73EE77'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0005
    end
    ::NPC_17_0007::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_5A11A7BC'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0006
    end
    ::NPC_17_0008::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_A5DD420A', id2mob(613):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0007
    end
    ::NPC_17_0009::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_2AE1ADC8'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0008
    end
    ::NPC_17_0010::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_7782DF9B', id2mob(613):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0009
    end
    ::NPC_17_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_44C80C78'), { prev = false, next = false })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0010
    end
end

local function run_dragon_scale_info(me, npc)
    local btn
    ::NPC_17_0012::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_9B0EC42E', id2item(20043):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_17_0013::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_8B54AB95', id2item(20043):name(), id2item(20045):name(), id2item(20044):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0012
    end
    ::NPC_17_0014::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_7CEF609E', id2item(20044):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0013
    end
    ::NPC_17_0015::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_0D96F11A', id2item(20045):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0014
    end
    ::NPC_17_0016::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_CF960C80'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0015
    end
    ::NPC_17_0017::
    btn = me:dialog(npc, text('SCRIPT_NPC_17_F9E331BE', id2item(20043):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_17_0016
    end

    local sel = me:list(npc, text('SCRIPT_NPC_17_2169B1E2'), { text('SCRIPT_NPC_17_3A3E6095'), text('MESSAGE_NO_CASUAL') }, { prev = false })
    if sel == nil then
        return
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_17_A7EC2437'), { prev = false, next = false })
        return
    end
    if sel ~= 1 then
        return
    end
    run_dragon_location_info(me, npc)
end

local function run_appraise_dragon_scale(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_17_15C9A203', id2item(20043):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_17_17312EC7'), { prev = false, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local r = math.random(1, 100)
    local s = math.random(1, 100)
    local reward = nil
    if r <= 30 and s <= 30 then
        reward = { ['item'] = { [ITEM_SURYONG_SCALE] = 1 } }
    elseif r >= 70 and s >= 70 then
        reward = { ['item'] = { [ITEM_HWARYONG_SCALE] = 1 } }
    end
    local code = me:exchange({ ['item'] = { [ITEM_DRAGON_SCALE] = 1 } },
        reward
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_17_C819AE65', name2item(ITEM_DRAGON_SCALE):name()),
            { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_17_C47EE3A6'), { prev = false, next = false })
        return
    end
    if reward ~= nil then
        if r <= 30 and s <= 30 then
            me:dialog(npc, text('SCRIPT_NPC_17_E2E029FF'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_17_95354875'), { prev = false, next = false })
        end
    else
        me:dialog(npc, text('SCRIPT_NPC_17_C3C94040'), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local sel = me:list(npc, text('SCRIPT_NPC_17_2B2C66B8'), {
            text('SCRIPT_NPC_17_B8DC274C', id2item(20043):name()),
            text('SCRIPT_NPC_17_ABDC72BF', id2item(20043):name()),
        }, { prev = false })
        if sel == nil then
            return
        end
        if sel == 1 then
            run_dragon_scale_info(me, npc)
        elseif sel == 2 then
            run_appraise_dragon_scale(me, npc)
        end
    end
}
