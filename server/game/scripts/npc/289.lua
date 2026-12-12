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

        button = me:dialog(npc, text('SCRIPT_NPC_289_3380ACC2'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_289_CF404983'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_289_7D054E94'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_289_BA00D2DE'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
