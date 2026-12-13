-- npc: 초패
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        if not me:has_items({ ["한왕"] = 1, ["초왕"] = 1 }) then
            local button = me:dialog(npc, text('SCRIPT_NPC_481_7639E2C2'),
                { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        local button = me:dialog(npc, text('SCRIPT_NPC_480_3F490EBD'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local cost = { ['item'] = { ["한왕"] = 1, ["초왕"] = 1 } }
        local reward = nil
        if math.random(1, 2) == 1 then
            reward = { ['item'] = { ["황매주"] = 1 } }
        end
        local code = me:exchange(cost, reward)
        if code == enum.exchange_result.LACK_COST then
            local btn = me:dialog(npc, text('SCRIPT_NPC_480_375F27A5'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_480_F7CB305D', id2item(8012):name()), { prev = false, next = false })
            return
        end
        if reward ~= nil then
            button = me:dialog(npc, text('SCRIPT_NPC_480_D826D68B'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_480_5E1DF7C6'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_480_143CD1B4'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_480_686F7463'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        else
            button = me:dialog(npc, text('SCRIPT_NPC_480_4F414355'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        end
    end
}
