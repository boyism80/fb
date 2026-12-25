-- npc: 우선녀
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local ACHIEVEMENT_CLEAR = 23
        local q = me:quest(quest.QUEST_CLEAR_SHIELD)
        local btn, sel

        if q == nil then
            ::NPC_77_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_77_CCC8CD0A'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_77_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_77_100368B0', id2npc(2):name()), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_77_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_77_0003::
            sel = me:list(npc, text('SCRIPT_NPC_77_88837E4D'), { text('SCRIPT_NPC_75_CED0DE0D'), text('SCRIPT_NPC_77_1C6B6015') }, { prev = false })
            if sel == nil then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_77_1C6B6015'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            q = me:start_quest(quest.QUEST_CLEAR_SHIELD)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(ACHIEVEMENT_CLEAR, text('SCRIPT_NPC_77_5E0474E1'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_77_599BB60F'), { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_77_98EF2E41', me:name()), { prev = false, next = false })
            return
        end

        if q:step() == 1 or q:step() == 2 then
            me:dialog(npc, text('SCRIPT_NPC_77_5269F1D7', id2npc(2):name()), { prev = false, next = false })
            return
        end

        local charcoal_essence_name = id2item(20137):name()
        if q:step() == 3 then
            if not me:has_items('정화비서', 1) then
                me:dialog(npc, text('SCRIPT_NPC_77_394B9198'), { prev = false, next = false })
                return
            end
            ::NPC_77_0004::
            btn = me:dialog(npc, text('SCRIPT_NPC_77_DB8E9E45'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_77_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_77_1885B12B'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_77_0004
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_77_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_77_C969E835', charcoal_essence_name, charcoal_essence_name), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_77_0005
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_77_0007::
            btn = me:dialog(npc, text('SCRIPT_NPC_77_407F084C', charcoal_essence_name), { prev = false, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_77_0006
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if not me:rmitem('정화비서', 1, ITEM_DELETE_TYPE.GIVE) then
                return
            end
            q:step(4)
            me:push_achievement(ACHIEVEMENT_CLEAR, text('SCRIPT_NPC_77_5DF4753C', id2npc(77):name()), 7, 1)
            return
        end

        if q:step() == 4 then
            local code = me:exchange({ ['item'] = { ['숯의정화'] = 3 } },
                { ['item'] = { ['정화의방패'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_77_406C809D', charcoal_essence_name), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_77_5E49A0C5', id2item(1015):name()), { prev = false, next = false })
                return
            end
            q:step(5)
            q:complete()
            me:push_achievement(ACHIEVEMENT_CLEAR, text('SCRIPT_NPC_77_B2CC30B4'), 7, 1)
            ::NPC_77_0008::
            btn = me:dialog(npc, text('SCRIPT_NPC_77_BF58633E'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_77_0009::
            btn = me:dialog(npc, text('SCRIPT_NPC_77_C0E5EFCF'), { prev = false, next = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_77_0008
            end
            return
        end
    end
}
