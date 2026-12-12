-- npc: 도성연
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOJAEYOUNG_HERB)
        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_108_2665FFDB'), { prev = false, next = false })
            return
        end

        if q:step() < 2 then
            ::NPC_108_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_108_2665FFDB'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_96721212'), { prev = true, next = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0001
            end
            return
        end

        if q:step() == 2 then
            ::NPC_108_0010::
            local btn = me:dialog(npc, text('SCRIPT_NPC_108_17B2814D', me:name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0011::
            btn = me:dialog(npc,
                '그나저나 말이지, 내 아들놈이 약초를 구해준게 기특해서 내가 선물을 하나 주려고 하는데 말이야, 아아 물론 구하기는 ' .. me:name() .. '씨가 구했지만서도, 아들놈도 고생을 했다고.', { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0010
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0012::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_5BC5A905'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0011
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0013::
            btn = me:dialog(npc,
                '내가 건강이 나빠진것도 도삭산의 흉한 기운 때문인듯 한데, 아들놈한테 방울 하나쯤 주고 싶구만.\n\n내 직접 가진 못하고, 어떻게든 구했으면 좋겠는데...',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0012
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, me:name() .. '씨가 하나 구해주시지 않겠소?', { '제가 구해드리겠습니다.', '저는 좀 바빠서..' }, { prev = false })
            if sel == nil then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_108_EE44BA9C'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            q:step(3)
            me:push_achievement(9, text('SCRIPT_NPC_108_9F2B0995'), 7, 1)
            ::NPC_108_0015::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_AF8F5997'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0016::
            btn = me:dialog(npc, me:name() .. '씨는 내 생명의 은인이니 292층으로 가는 지름길로 보내주지.', { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0015
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local warp_sel, warp_btn = me:list(npc, text('SCRIPT_NPC_108_58D270D5'), { text('SCRIPT_NPC_108_C67C946B'), text('SCRIPT_NPC_108_DDEA43C2') })
            if warp_btn ~= DIALOG_RESULT.QUIT and warp_sel == 1 then
                local map = id2map(1091)
                if map ~= nil then
                    me:map(map, { 16, 37 })
                end
            end
            return
        end

        if q:step() == 3 then
            local btn
            if not me:has_items('인어의방울', 1) then
                local warp_sel, warp_btn = me:list(npc, text('SCRIPT_NPC_108_6DCBC361'),
                    { '네, 보내주십시오.', '나중에 가겠습니다.' })
                if warp_btn ~= DIALOG_RESULT.QUIT and warp_sel == 1 then
                    local map = id2map(1091)
                    if map ~= nil then
                        me:map(map, { 16, 37 })
                    end
                end
                return
            end
            ::NPC_108_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_A0045A21'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0021::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_B8558B38'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0020
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0022::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_39DFF14C'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0021
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, me:name() .. '씨, 인어의거울도 좀 구해다 주실수 없겠소?',
                { '네, 구하는 김에 거울도 구하지요.', '갑자기 바쁜 일이 생겨서...' }, { prev = false })
            if sel == nil then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_108_2B43162B'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            if not me:rmitem('인어의방울', 1, ITEM_DELETE_TYPE.GIVE) then
                return
            end
            q:step(4)
            btn = me:dialog(npc, text('SCRIPT_NPC_108_312151CD'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local warp_sel, warp_btn = me:list(npc, text('SCRIPT_NPC_108_3D5AFF90'), { text('SCRIPT_NPC_108_C67C946B'), text('SCRIPT_NPC_108_DDEA43C2') })
            if warp_btn ~= DIALOG_RESULT.QUIT and warp_sel == 1 then
                local map = id2map(1091)
                if map ~= nil then
                    me:map(map, { 16, 37 })
                end
            end
            return
        end

        if q:step() == 4 then
            local btn
            if not me:has_items('인어의거울', 1) then
                local warp_sel, warp_btn = me:list(npc, text('SCRIPT_NPC_108_E328450E'),
                    { '네, 보내주십시오.', '나중에 가겠습니다.' })
                if warp_btn ~= DIALOG_RESULT.QUIT and warp_sel == 1 then
                    local map = id2map(1091)
                    if map ~= nil then
                        me:map(map, { 16, 37 })
                    end
                end
                return
            end
            ::NPC_108_0030::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_9A233E42'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0031::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_108_BF5DDBAE'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0030
            end
            local code = me:exchange({ ['item'] = { ['인어의거울'] = 1 } },
                { ['item'] = { ['봉마의목걸이'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_108_3784FB97'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_108_1BF31946'), { prev = false, next = false })
                return
            end
            q:step(5)
            me:push_achievement(9, text('SCRIPT_NPC_108_0120C4BA'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_108_44ECAA5C'), { prev = false, next = false })
            return
        end

        me:dialog(npc, me:name() .. '씨군, 요세 잘 지내나? 당신 덕분에 감사한일이 정말 많소.', { prev = false, next = false })
    end
}
