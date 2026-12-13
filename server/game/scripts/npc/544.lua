-- npc: 부여성북문지기
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JINHWANG)
        if q == nil or q:step() ~= 2 then
            return
        end

        local button, sel, list_btn
        if not me:has_items("종이쪽지", 1) then
            button = me:dialog(npc, text('SCRIPT_NPC_544_07F71173'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_544_0002
        end

        ::NPC_544_0000::
        button = me:dialog(npc, text('SCRIPT_NPC_544_514A49BE', id2item(12414):name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_544_0001::
        sel, list_btn = me:list(npc, text('SCRIPT_NPC_544_2BB59265'), {
            text('SCRIPT_NPC_544_41E85B66'),
            text('SCRIPT_NPC_544_D59F7273'),
        }, { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_544_0000
        end
        if sel == nil or sel ~= 1 then
            return
        end

        ::NPC_544_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_544_379E2C39'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_544_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_544_FBC8427C', id2item(12416):name()),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_544_0002
        end

        local required = {}
        if me:has_items("종이쪽지", 1) then
            required["종이쪽지"] = 1
        end
        local code = me:exchange({ ['item'] = required },
            { ['item'] = { ["천상복숭아"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_544_AA706F8B', id2item(12414):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_543_73522C42'), { prev = false, next = false })
            return
        end

        me:push_achievement(511, text('SCRIPT_NPC_544_0D230829'), 7, 20)
        q:step(3)
    end
}
