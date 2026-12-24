-- npc: 천성랑
local npc = require('lib.npc')
local quest = require('lib.quest')

local QUEST_STATS = {
    [CLASS.WARRIOR] = { min_hp = 600000, min_mp = 0 },
    [CLASS.ROGUE]   = { min_hp = 600000, min_mp = 0 },
    [CLASS.MAGE]    = { min_hp = 300000, min_mp = 500000 },
    [CLASS.POET]    = { min_hp = 250000, min_mp = 250000 },
}

local function meets_4th_promotion_quest_requirements(me)
    if me:promotion() < 3 then
        return false, text('SCRIPT_NPC_96_32FE413A')
    end
    if me:level() < 99 then
        return false, text('SCRIPT_NPC_96_80F67033')
    end
    local stats = QUEST_STATS[me:class()]
    if not stats then
        return false, text('SCRIPT_NPC_96_E1B28A41')
    end
    if me:base_hp() < stats.min_hp or me:base_mp() < stats.min_mp then
        return false, text('SCRIPT_NPC_96_80F67033')
    end
    return true
end

return {
    on_click = function(me, npc_obj)
        local selected, button = me:pursuit(npc_obj, text('SCRIPT_NPC_96_4F604C01'), {
            text('SCRIPT_NPC_96_25580112'),
        })
        if button == DIALOG_RESULT.QUIT or selected ~= 1 then
            return
        end
        if me:promotion() >= 4 then
            local done = me:quest(quest.QUEST_MUTA)
            if done and not done:completed() and done:step() >= 7 then
                done:complete()
            end
            me:dialog(npc_obj, text('SCRIPT_LIB_NPC_C4985E49'), { prev = false, next = false })
            return
        end

        local q = me:quest(quest.QUEST_MUTA)
        if q and (q:completed() or q:step() >= 7) then
            if me:promotion() < 3 then
                me:dialog(npc_obj, text('SCRIPT_LIB_NPC_32FE413A'), { prev = false, next = false })
                return
            end
            local waived = q:completed() and not me:has_items('반고의심장', 1)
            if not waived and not me:has_items('반고의심장', 1) then
                me:dialog(npc_obj, text('SCRIPT_LIB_NPC_0538D891', id2item(20156):name()), { prev = false, next = false })
                return
            end
            npc.promotion_4th(me, npc_obj, not waived, q)
            return
        end

        local ok, err_msg = meets_4th_promotion_quest_requirements(me)
        if not ok then
            me:dialog(npc_obj, err_msg, { prev = false, next = false })
            return
        end
        local started = me:start_quest(quest.QUEST_MUTA)
        if started == nil then
            me:dialog(npc_obj, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
            return
        end
        me:dialog(npc_obj,
            text('SCRIPT_NPC_96_79F7E967'),
            { prev = false, next = false, wide = true })
    end
}
