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

        if step == 6 then
            ::NPC_542_0000::
            button = me:dialog(npc, text('SCRIPT_NPC_542_008C8F60'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_542_0001::
            button = me:dialog(npc, text('SCRIPT_NPC_542_ABB11339'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0000
            end

            ::NPC_542_0002::
            button = me:dialog(npc,
                "음.. 혈황검이란 것이 중국황실의 보물인 진황보검의 반쪽이란 말이지. 나야 원래 재물에 관심이 없으니 혈황검에 대한 소식을 듣게 되면 자네에게 알려주겠네.",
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
            button = me:dialog(npc, text('SCRIPT_NPC_542_BE765A97'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_542_0006::
            button = me:dialog(npc, text('SCRIPT_NPC_542_F646F408'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_542_0005
            end

            ::NPC_542_0007::
            button = me:dialog(npc, text('SCRIPT_NPC_542_CD5BFBD2'),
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
                    text('SCRIPT_NPC_542_CD5BFBD2'),
                    { prev = false, next = false })
                return
            end

            if not me:rmitem({ ["강시의손톱"] = 100 }, ITEM_DELETE_TYPE.GIVE) then
                if not me:has_items("강시의손톱", 100) then
                    me:dialog(npc, text('SCRIPT_NPC_542_2399AAB9'), { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_542_C8D248DF'), { prev = false, next = false })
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
            button = me:dialog(npc, text('SCRIPT_NPC_542_252AD529'), { prev = true, next = true })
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
            button = me:dialog(npc, text('SCRIPT_NPC_542_252AD529'), { prev = true, next = false })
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
            me:dialog(npc, text('SCRIPT_NPC_542_0B4C537B'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_368_8D36395C'), { prev = false, next = false })
            return
        end

        me:push_achievement(511, text('SCRIPT_NPC_542_9CD254E4'), 7, 20)
        q:step(9)

        ::NPC_542_0011::
        button = me:dialog(npc, text('SCRIPT_NPC_542_498DB3CD'),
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
