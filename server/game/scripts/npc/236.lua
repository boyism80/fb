-- npc: 남천좌상

local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local BONE_COUNT = 500
        local q = me:quest(quest.QUEST_HOO_KILL)

        if q == nil then
            ::NPC_236_0001::
            local btn = me:dialog(npc,
                '요즘 백성들이 후를 두려워해서 집밖으로 다니는것 조차 두려워하고 있다네. 일정한 곳에 머물지 않고 땅을 파고 어디든지 돌아다니기 때문에 더욱 두려운 존재야.',
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_E7B18E57'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0012::
            local sel = me:list(npc, text('SCRIPT_NPC_236_5F7229F6'), { text('SCRIPT_NPC_236_FE1DA7C0'), text('SCRIPT_NPC_236_EBDE4ABD') },
                { prev = false })
            if sel == nil or sel ~= 1 then
                return
            end
            ::NPC_236_0003::
            btn = me:dialog(npc,
                '고맙네. 후는 번식력도 강해서 한번에 ' .. BONE_COUNT .. '마리 이상 잡지 않으면 금방 다시 번식을 한다네. 후는 여러종류가 있지만, 어떤 종류든 후를 잡으면 뼈를 남긴다네.',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0012
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0004::
            btn = me:dialog(npc,
                '자네가 후를 ' .. BONE_COUNT .. '마리 이상 잡았다는 증거로, ' .. BONE_COUNT .. '마리의 뼈를 가지고 오면 내 포상을 하지. \'후의뼈\' ' .. BONE_COUNT .. '개라네.',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0003
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q = me:start_quest(quest.QUEST_HOO_KILL)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(38, text('SCRIPT_NPC_236_7E5C1EF4'), 7, 1)
            return
        end

        if q:completed() then
            me:dialog(npc, me:name() .. '씨 아니오? 저번엔 정말 감사했소. 덕분에 백성들의 고민을 한결 덜어주었다네.', { prev = false, next = false })
            return
        end

        if q:step() == 1 then
            local btn
            if not me:has_items('후의뼈', BONE_COUNT) then
                me:dialog(npc, text('SCRIPT_NPC_236_FB7EB79C', BONE_COUNT, BONE_COUNT),
                    { prev = false, next = false })
                return
            end
            ::NPC_236_0005::
            btn = me:dialog(npc,
                BONE_COUNT .. '마리를 잡는데 성공했군! 하지만 아직 일이 끝난게 아닐세. 미리 얘기를 하지 않았지만 후라는 녀석은 마계천신이라는 왕이 있어서 그 왕이 사라지지 않는 이상 시간이 지나면 더욱 강하게 되살아나지.',
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_DDE6675D'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0005
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_236_B1B00FC3'), { text('SCRIPT_NPC_236_FDBE7093'), text('SCRIPT_NPC_236_6C09C7B6') },
                { prev = false })
            if sel == nil or sel ~= 1 then
                return
            end
            if not me:rmitem('후의뼈', BONE_COUNT, ITEM_DELETE_TYPE.GIVE) then
                return
            end
            q:step(2)
            me:push_achievement(38, text('SCRIPT_NPC_236_5C4544EE'), 7, 1)
            ::NPC_236_0007::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_AD45574F'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0008::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_5E339F47'), { prev = true, next = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0007
            end
            return
        end

        if q:step() == 2 then
            local btn
            if not me:has_items('마계천신의뼈', 1) then
                me:dialog(npc, text('SCRIPT_NPC_236_6770BFB1'), { prev = false, next = false })
                return
            end
            ::NPC_236_0009::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_91F986FA'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_D9EFF68A'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0009
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0011::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_236_C7B85CFC'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0010
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_236_D24F5A01'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0011
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            local code = me:exchange({ ['item'] = { ['마계천신의뼈'] = 1 } },
                { ['item'] = { ['강철투구'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_236_FF26A390'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_236_AED7A195'), { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(38, text('SCRIPT_NPC_236_BF3A565B'), 6, 1)
            return
        end
    end
}
