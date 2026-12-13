-- npc: 설원조합사3
local enum = require('lib.enum')
local MATERIAL_NAME = "눈꽃얼음"
local MATERIAL_COUNT = 50
local REWARD_NAME = "활력의귀걸이"
local SUCCESS_PERCENT = 20

local function do_craft(me, npc)
    local cost = { [MATERIAL_NAME] = MATERIAL_COUNT }
    local reward = nil
    if math.random(1, 100) <= SUCCESS_PERCENT then
        reward = { ['item'] = { [REWARD_NAME] = 1 } }
    end
    local code = me:exchange({ ['item'] = cost }, reward)
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_434_5929149F', id2item(10733):name()), { prev = false, next = false })
        return false
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_345_41956E2D', name2item(REWARD_NAME):name()), { prev = false, next = false })
        return true
    end
    if reward == nil then
        me:dialog(npc, text('SCRIPT_NPC_434_E60B28BD'), { prev = false, next = false })
    else
        me:dialog(npc, text('SCRIPT_NPC_439_64305F70', name2item(REWARD_NAME):name()), { prev = false, next = false })
    end
    return true
end

return {
    on_click = function(me, npc)
        local sel, btn = me:list(npc, text('SCRIPT_NPC_434_100187B1', name2item(REWARD_NAME):name(), id2item(10733):name()),
            { text('SCRIPT_NPC_434_88CF80A9'), text('SCRIPT_NPC_434_0CEE416A') },
            { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_434_F72F97C7'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end

        local d = me:dialog(npc, text('SCRIPT_NPC_434_2BBE6AB8', id2item(10733):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_440_82604D77', name2item(REWARD_NAME):name(), id2item(10733):name()),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_440_4BF99D73', name2item(REWARD_NAME):name(), id2item(10733):name()),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        sel, btn = me:list(npc, text('SCRIPT_NPC_434_0D856068'), { text('SCRIPT_NPC_434_4547B7CD'), text('SCRIPT_NPC_434_7849F79D') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_434_F72F97C7'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end

        d = me:dialog(npc, text('SCRIPT_NPC_439_261494DB', name2item(REWARD_NAME):name(), id2item(10733):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_438_35142CB1'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_438_345E666C'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_438_6C7DB834'), { prev = false, next = false })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        do_craft(me, npc)
    end
}
