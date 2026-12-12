-- npc: 도삭산대신선
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOJAECHUN)
        if q == nil then
            return
        end
        if q:completed() then
            return
        end
        if q:step() ~= 1 then
            return
        end

        if not me:has_items("신선의책", 1) then
            return
        end

        ::NPC_368_0000::
        local button = me:dialog(npc, text('SCRIPT_NPC_368_C8E3474F'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_368_0001::
        button = me:dialog(npc, text('SCRIPT_NPC_368_7630F84C'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_368_0000
        end

        ::NPC_368_0002::
        button = me:dialog(npc,
            "자네가 구해온 이 신선의책으로 인해서 이제 도삭산은 점점 질서를 찾아갈 것이네. 내 '도삭산의서'를 줄테니 소중히 간직하고 잘 쓰도록 하게나. 이 책은 도삭산의황금봉, 수정해골등과 함께 어딘가에 쓸 곳이 있을 것이네.",
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_368_0001
        end

        button = me:dialog(npc, text('SCRIPT_NPC_368_DBB4327A'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local code = me:exchange({ ['item'] = { ["신선의책"] = 1 } },
            { ['item'] = { ["도삭산의서"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_368_DF76D7F4'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_368_8D36395C'), { prev = false, next = false })
            return
        end

        local map = id2map(1034)
        if map then
            me:map(map, { 14, 14 })
        end

        me:push_achievement(47, text('SCRIPT_NPC_368_4CB7D205'), 6, 25)
        q:complete()
    end
}
