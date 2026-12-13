-- npc: 병든아이어머니
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        if me:level() < 56 then
            me:dialog(npc, text('SCRIPT_NPC_233_6CF49F3D'), { prev = false, next = false })
            return
        end

        local q = me:quest(quest.QUEST_SICK_CHILD)

        if q == nil then
            local sel, btn = me:list(npc, text('SCRIPT_NPC_233_342414FF'),
                { text('SCRIPT_NPC_233_8227773B'), text('SCRIPT_NPC_233_9FA6F33C') }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel ~= 1 then
                return
            end
            ::NPC_233_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_233_EA889EA2'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_233_0002::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_233_FB6B5749'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_233_0001
            end
            ::NPC_233_0003::
            sel, btn = me:list(npc, text('SCRIPT_NPC_233_6D7102E2'),
                { text('SCRIPT_NPC_233_C5A252F4'), text('SCRIPT_NPC_233_41915F37') }, { prev = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_233_0002
            end
            if sel ~= 1 then
                return
            end
            q = me:start_quest(quest.QUEST_SICK_CHILD)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(36, text('SCRIPT_NPC_233_AD957679'), 7, 1)
            ::NPC_233_0004::
            btn = me:dialog(npc, text('SCRIPT_NPC_233_E38A1A96'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_233_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_233_584C3D86', text('MAP_NAME_862')), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_233_0004
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_233_1A61D856'),
                { prev = true, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_233_0005
            end
            return
        end

        if q:step() == 1 then
            if not me:has_items('삼전신보탕', 1) then
                me:dialog(npc, text('SCRIPT_NPC_233_63F756B7', text('MAP_NAME_862')), { prev = false, next = false })
                return
            end
            local sel, btn = me:list(npc, text('SCRIPT_NPC_233_B3759947'),
                { text('SCRIPT_NPC_233_8E8B3B78'), text('SCRIPT_NPC_233_6E1BD2D0') }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                local code = me:exchange({ ['item'] = { ['삼전신보탕'] = 1 } },
                    { ['item'] = { ['청자다람쥐인형'] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_233_63F756B7', text('MAP_NAME_862')), { prev = false, next = false })
                    return
                elseif code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_233_9EA56727', id2item(10265):name()), { prev = false, next = false })
                    return
                end
                q:step(2)
                me:push_achievement(36, text('SCRIPT_NPC_233_C54112A5'), 7, 1)
                ::NPC_233_0006::
                btn = me:dialog(npc, text('SCRIPT_NPC_233_F66527A3'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_233_0007::
                btn = me:dialog(npc, text('SCRIPT_NPC_233_C1F7F4FD'),
                    { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_233_0006
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_233_80B784FE'),
                    { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
            elseif sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_233_E0F2D7E3'), { prev = false, next = false })
            end
            return
        end

        if q:step() == 0 then
            local sel, btn = me:list(npc, text('SCRIPT_NPC_233_342414FF'),
                { text('SCRIPT_NPC_233_8227773B'), text('SCRIPT_NPC_233_9FA6F33C') }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel ~= 1 then
                return
            end
            ::NPC_233_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_233_EA889EA2'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_233_0012::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_233_FB6B5749'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_233_0011
            end
            ::NPC_233_0013::
            sel, btn = me:list(npc, text('SCRIPT_NPC_233_6D7102E2'),
                { text('SCRIPT_NPC_233_C5A252F4'), text('SCRIPT_NPC_233_41915F37') }, { prev = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_233_0012
            end
            if sel ~= 1 then
                return
            end
            q:step(1)
            me:push_achievement(36, text('SCRIPT_NPC_233_AD957679'), 7, 1)
            ::NPC_233_0014::
            btn = me:dialog(npc, text('SCRIPT_NPC_233_E38A1A96'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_233_0015::
            btn = me:dialog(npc, text('SCRIPT_NPC_233_584C3D86', text('MAP_NAME_862')), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_233_0014
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_233_1A61D856'),
                { prev = true, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_233_0015
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_233_D3162007'), { prev = false, next = false })
    end
}
