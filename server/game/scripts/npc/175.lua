-- npc: 고구려무도가
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_MARTIAL)
        local btn

        if q == nil then
            ::NPC_175_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_175_B1CBBC67'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_175_0002::
            btn = me:dialog(npc,
                '내 얼마전에 듣기로는 만리장성 부근에 출중한 무술 기량을 가진 사람들이 보인다 하던데. 그들은 모두 승려차림이었다하오.\n\n그들의 절기를 꼭 한번 실제로 보고 배우고싶은데 마땅한 기회가 없구려.',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_175_0001
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_175_A9C4D2B9'),
                { '중국가는길이니 그렇게하겠소.', '난 무술에 별로 관심이 없소.' })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            q = me:start_quest(quest.QUEST_MARTIAL)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(26, text('SCRIPT_NPC_175_92189B2D'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_175_F959B041'), { prev = false, next = false })
            return
        end

        if q:step() == 0 then
            ::NPC_175_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_175_B1CBBC67'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_175_0004::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_175_B913BB13'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_175_0003
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_175_A9C4D2B9'),
                { '중국가는길이니 그렇게하겠소.', '난 무술에 별로 관심이 없소.' })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            q:step(1)
            me:push_achievement(26, text('SCRIPT_NPC_175_92189B2D'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_175_F959B041'), { prev = false, next = false })
            return
        end

        if q:step() < 4 then
            local has_baekyeoljang = false
            for _, sp in pairs(me:spells() or {}) do
                if sp:model():name() == '백열장' then
                    has_baekyeoljang = true
                    break
                end
            end
            if not has_baekyeoljang then
                me:dialog(npc, text('SCRIPT_NPC_175_F26289E5'), { prev = false, next = false })
                return
            end
            ::NPC_175_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_175_6AFDCE53'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_175_0006::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_175_D4A0B227'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_175_0005
            end
            btn = me:dialog(npc,
                text('SCRIPT_NPC_175_61809200'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem('청동손목보호대', 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_113_73BF16CB', text('SCRIPT_NPC_175_D6542401')),
                    { prev = false, next = false })
                return
            end
            q:step(4)
            me:dialog(npc, text('SCRIPT_NPC_175_F8FEBB04'), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_175_A136216A'), { prev = false, next = false })
    end
}
