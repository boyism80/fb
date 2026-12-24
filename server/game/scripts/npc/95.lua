-- npc: 무타
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_MUTA)
        if q == nil or q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_95_C4C717E6'), { prev = false, next = false })
            return
        end

        local step = q:step()
        local btn
        if step == 0 then
            ::NPC_95_0001::
            if me:dialog(npc, text('SCRIPT_NPC_95_F8D96E93'), { prev = false, next = false, wide = true }) == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_95_0002::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_F51DFA6C'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0001
            end
            ::NPC_95_0003::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_C6DFB850'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0002
            end
            ::NPC_95_0004::
            local choice, list_btn = me:list(npc, text('SCRIPT_NPC_95_C7509A29'), {
                text('SCRIPT_NPC_95_A53B525B'),
                text('SCRIPT_NPC_95_B8A65A87'),
            }, { prev = true, wide = true })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if list_btn == DIALOG_RESULT.PREV then
                goto NPC_95_0003
            end
            if choice ~= 1 then
                me:dialog(npc, text('SCRIPT_NPC_95_14654DCF'), { prev = false, next = false, wide = true })
                return
            end

            ::NPC_95_0005::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_E6A0855B'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0004
            end
            ::NPC_95_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_95_20A4F51F'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0005
            end
            ::NPC_95_0007::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_15492B04'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0006
            end
            ::NPC_95_0008::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_4EC75F1D', text('MAP_NAME_862')),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0007
            end

            q:step(1)
            me:push_achievement(7, text('SCRIPT_NPC_95_5DE2B557'), 7, 16)
            me:dialog(npc, text('SCRIPT_NPC_95_4DCB2591', text('MAP_NAME_862')), { prev = false, next = false, wide = true })
        end

        if step == 1 then
            if not me:rmitem('소호의증표', 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_95_4DCB2591', text('MAP_NAME_862')), { prev = false, next = false })
                return
            end

            q:step(2)
            ::NPC_95_0009::
            btn = me:dialog(npc, text('SCRIPT_NPC_95_392DC17E'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_95_0010::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_F03E5930'),
                { prev = true, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0009
            end
        end

        if step == 2 then
            if not me:rmitem('전욱의증표', 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_95_000029C7', text('MAP_NAME_22')), { prev = false, next = false })
                return
            end

            q:step(3)
            ::NPC_95_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_95_1511245F', text('MAP_NAME_14')),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_95_0012::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_F03E5930'),
                { prev = true, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0011
            end
        end

        if step == 3 then
            if not me:rmitem('제곡의증표', 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_95_638BB007', text('MAP_NAME_14')), { prev = false, next = false })
                return
            end

            q:step(4)
            ::NPC_95_0013::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_AED33A9B'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_95_0014::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_F03E5930'),
                { prev = true, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0013
            end
        end

        if step == 4 then
            if not me:rmitem('요제의증표', 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_95_B0725C8C'), { prev = false, next = false })
                return
            end

            q:step(5)
            ::NPC_95_0015::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_7EE14D50', text('MAP_NAME_927')),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_95_0016::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_F03E5930'),
                { prev = true, next = false, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0015
            end
        end

        if step == 5 then
            if not me:rmitem('순제의증표', 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_95_44E64526', text('MAP_NAME_927')), { prev = false, next = false })
                return
            end

            q:step(6)
            ::NPC_95_0017::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_7D46DBA3'),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_95_0018::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_0AF2306A'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0017
            end
            ::NPC_95_0019::
            local choice2, list_btn = me:list(npc, text('SCRIPT_NPC_95_A1AB8332'), {
                text('SCRIPT_NPC_95_CC2FE20B'),
                text('SCRIPT_NPC_95_BDE4F3A3'),
            }, { prev = true, wide = true })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if list_btn == DIALOG_RESULT.PREV then
                goto NPC_95_0018
            end
            ::NPC_95_0020::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_6AE3EAC9', text('MAP_NAME_927')),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0019
            end
            ::NPC_95_0021::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_F03E5930'),
                { prev = true, next = false, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0020
            end
        end

        if step == 6 then
            if not me:has_items('반고의심장', 1) then
                me:dialog(npc, text('SCRIPT_NPC_95_A3460D30', text('MAP_NAME_927')), { prev = false, next = false })
                return
            end

            q:step(7)
            ::NPC_95_0022::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_03D1E80E'),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_95_0023::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_95_301F6CB8', id2npc(96):name()),
                { prev = true, next = false, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_95_0022
            end
        end
    end
}
