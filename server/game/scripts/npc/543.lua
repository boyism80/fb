-- npc: 장안성간수
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JINHWANG)
        if q == nil or q:step() ~= 1 then
            me:dialog(npc, "....", { prev = false, next = false })
            return
        end

        ::NPC_543_0000::
        local button = me:dialog(npc, text('SCRIPT_NPC_543_3BC77917'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_543_0001::
        button = me:dialog(npc, text('SCRIPT_NPC_543_B7FDF883'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_543_0000
        end

        ::NPC_543_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_543_3D53DF70'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_543_0001
        end

        ::NPC_543_0003::
        button = me:dialog(npc,
            "자네에게선 뭔가 범상치 않은 기운이 느껴지는군. 나는 보잘것없는 간수지만 자네를 도와주고 싶군. 내 절친한 친구하나가 부여성 북문을 지키고 있는데 그가 아마 천상복숭아를 가지고있을거야.",
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_543_0002
        end

        ::NPC_543_0004::
        button = me:dialog(npc, text('SCRIPT_NPC_543_C1346042'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if me:mkitem("종이쪽지", 1) == nil then
            me:dialog(npc, text('SCRIPT_NPC_543_73522C42'), { prev = false, next = false })
            return
        end

        q:step(2)
    end
}
