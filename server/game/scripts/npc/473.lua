-- npc: 봉쇄장군
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_473_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_473_DF21AA70'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_473_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_473_384161FA'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_473_0001
        end

        ::NPC_473_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_473_58720F4F'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_473_0002
        end

        ::NPC_473_0004::
        button = me:dialog(npc, text('SCRIPT_NPC_473_48D2150E'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_473_0003
        end

        ::NPC_473_0005::
        button = me:dialog(npc, text('SCRIPT_NPC_473_D9A7489D'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_473_0004
        end

        ::NPC_473_0006::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_473_469D19AF'), { text('SCRIPT_NPC_473_D01799E6'), text('SCRIPT_NPC_473_36F32D5C') }, { prev = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_473_0005
        end
        if sel == 2 then
            return
        end
        local code = me:exchange({ ['money'] = 10000 }, { ['item'] = { ["마른갈대"] = 10 } })
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_473_B38C26C5'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_473_32E4824B'), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_473_06420732'), { prev = false, next = false })
    end
}
