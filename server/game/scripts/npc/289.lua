-- npc: 기선
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_289_F306EC40'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if not me:has_items("황매주", 1) then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_289_FBD6BC4C', me:name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local code = me:exchange({ ['item'] = { ["황매주"] = 1 } },
            { ['item'] = { ["용의골무"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_289_D4D02EF6', id2item(8012):name()), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_289_CF404983'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_289_7E419002', id2item(8012):name()), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_289_BF3DAFE3', id2item(12229):name()), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
