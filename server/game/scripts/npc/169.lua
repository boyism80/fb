-- npc: 고구려선원
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DRAGON_KING)
        if q == nil or q:step() ~= 10 then
            me:dialog(npc, text('SCRIPT_NPC_169_E805A7A4'), { prev = false, next = false })
            return
        end
        if not me:has_items("내통문서", 1) then
            me:dialog(npc, text('SCRIPT_NPC_169_E805A7A4'), { prev = false, next = false })
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_157_545A143B'), { text('SCRIPT_NPC_169_20022EB2'), text('SCRIPT_NPC_169_62DB6568') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
            return
        end

        local btn
        ::NPC_169_0001::
        btn = me:dialog(npc, text('SCRIPT_NPC_169_4ABAE844'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_169_0002::
        btn = me:dialog(npc, text('SCRIPT_NPC_169_7421A7B8'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_169_0001
        end

        sel, list_btn = me:list(npc, text('SCRIPT_NPC_169_3FCFB8E0'), { text('SCRIPT_NPC_169_F90B87DD') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(npc, text('SCRIPT_NPC_169_295821E2'), { "......" }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        ::NPC_169_0003::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_169_CCC8E653'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_169_0004::
        btn = me:dialog(npc, text('SCRIPT_NPC_169_7093C8E3'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_169_0003
        end
        ::NPC_169_0005::
        btn = me:dialog(npc, text('SCRIPT_NPC_169_5250FD2C'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_169_0004
        end

        sel, list_btn = me:list(npc, " ",
            { text('SCRIPT_NPC_169_C3DABC69'), text('SCRIPT_NPC_169_6A676A79'), text('SCRIPT_NPC_169_1D682A70'), text('SCRIPT_NPC_169_62AB371E'), text('SCRIPT_NPC_169_3E7F7F27') },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 5 then
            return
        end

        local code = me:exchange({ ['item'] = { ["내통문서"] = 1 } },
            { ['item'] = { ["번역된내통문서"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_169_E805A7A4'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_169_5E49A0C5', id2item(10228):name()), { prev = false, next = false })
            return
        end
        me:push_achievement(19, text('SCRIPT_NPC_169_B079EA8C', id2item(10228):name()), 7, 1)
        me:dialog(npc, text('SCRIPT_NPC_169_9613D029'), { prev = false, next = false })
    end
}
