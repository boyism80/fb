-- npc: 영환도사
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JINHWANG)
        if q == nil then
            return
        end
        if q:completed() then
            return
        end

        local step = q:step()
        local button

        local grudge_ghost_name = id2mob(540):name()
        if step == 6 then
            ::NPC_542_0000::
            button = me:dialog(npc, text('SCRIPT_NPC_542_008C8F60'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_542_0001::
            button = me:dialog(npc, text('SCRIPT_NPC_542_D7CA0115', id2item(12418):name()), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0000
            end

            ::NPC_542_0002::
            button = me:dialog(npc,
                text('SCRIPT_NPC_542_EF453AF0', id2item(12418):name()),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0001
            end

            ::NPC_542_0003::
            button = me:dialog(npc, text('SCRIPT_NPC_542_ECE73C36'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0002
            end

            ::NPC_542_0004::
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_542_8B794DA6'), {
                text('SCRIPT_NPC_542_3A3EFC1A'),
                text('SCRIPT_NPC_542_BD37C474'),
            }, { prev = true })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if list_btn == DIALOG_RESULT.PREV then
                goto NPC_542_0003
            end
            if sel == nil or sel ~= 1 then
                return
            end

            ::NPC_542_0005::
            button = me:dialog(npc, text('SCRIPT_NPC_542_02A6A230', id2item(12418):name()), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_542_0006::
            button = me:dialog(npc, text('SCRIPT_NPC_542_D153DDD9', grudge_ghost_name),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0005
            end

            ::NPC_542_0007::
            button = me:dialog(npc, text('SCRIPT_NPC_542_F25EA945', id2item(10032):name(), grudge_ghost_name),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0006
            end

            me:push_achievement(511, text('SCRIPT_NPC_542_D9560C39'), 7, 20)
            q:step(7)
            return
        end

        if step == 7 then
            if not me:has_items("강시의손톱", 100) then
                button = me:dialog(npc,
                    text('SCRIPT_NPC_542_F25EA945', id2item(10032):name(), grudge_ghost_name),
                    { prev = false, next = false })
                return
            end

            if not me:rmitem({ ["강시의손톱"] = 100 }, ITEM_DELETE_TYPE.GIVE) then
                if not me:has_items("강시의손톱", 100) then
                    me:dialog(npc, text('SCRIPT_NPC_542_B061ACC3', id2item(10032):name()), { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_542_A5637DEF', id2item(10032):name()), { prev = false, next = false })
                end
                return
            end

            q:step(8)

            ::NPC_542_0008::
            button = me:dialog(npc, text('SCRIPT_NPC_542_09581963'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_542_0009::
            button = me:dialog(npc, text('SCRIPT_NPC_542_BDACDDE2', grudge_ghost_name, grudge_ghost_name), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0008
            end

            ::NPC_542_0010::
            button = me:dialog(npc, text('SCRIPT_NPC_542_2AA8BCC9'), { prev = true, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0009
            end
            return
        end

        if step ~= 8 then
            return
        end

        if not me:has_items("만년원귀의손톱", 1) then
            ::NPC_542_0018::
            button = me:dialog(npc, text('SCRIPT_NPC_542_09581963'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_542_0019::
            button = me:dialog(npc, text('SCRIPT_NPC_542_BDACDDE2', grudge_ghost_name, grudge_ghost_name), { prev = true, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0018
            end
            return
        end

        local code = me:exchange({ ['item'] = { ["만년원귀의손톱"] = 1 } },
            { ['item'] = { ["혈황검"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_542_A5637DEF', id2item(20111):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_368_8D36395C'), { prev = false, next = false })
            return
        end

        me:push_achievement(511, text('SCRIPT_NPC_542_E014DCC4', id2item(12418):name()), 7, 20)
        q:step(9)

        ::NPC_542_0011::
        button = me:dialog(npc, text('SCRIPT_NPC_542_8F631C10', grudge_ghost_name, grudge_ghost_name),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_542_0012::
        button = me:dialog(npc, text('SCRIPT_NPC_542_769304E2'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_542_0011
        end

        ::NPC_542_0013::
        button = me:dialog(npc, text('SCRIPT_NPC_542_BED5A62B'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_542_0012
        end

        ::NPC_542_0014::
        button = me:dialog(npc, text('SCRIPT_NPC_542_4034F7BE'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_542_0013
        end

        ::NPC_542_0015::
        button = me:dialog(npc, text('SCRIPT_NPC_542_9D550117'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_542_0014
        end

        ::NPC_542_0016::
        button = me:dialog(npc, text('SCRIPT_NPC_542_A52BB635'), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_542_0015
        end
    end
}
