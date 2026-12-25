-- npc: 황만령
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_500 = 13
local REQUIRED_ITEMS = {
    ['도삭산살쾡이가죽'] = 300,
    ['도삭산악어비늘'] = 200,
}
local REWARD_500 = '수정의귀걸이'

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOTAEYEON)
        if q == nil then
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_106_74867891'), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step == 2 then
            ::NPC_106_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_106_A2208E25', me:name(), id2mob(430):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_106_0002::
            local wildcat_name = id2mob(532):name()
            btn = me:dialog(npc,
                text('SCRIPT_NPC_106_1EED2BC9', wildcat_name),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_106_0001
            end
            ::NPC_106_0003::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_106_313FE58C', text('MAP_NAME_976')),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_106_0002
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_106_CB768A8C', id2mob(430):name(), wildcat_name),
                { text('SCRIPT_NPC_106_FE1DA7C0'), text('SCRIPT_NPC_106_EBDE4ABD') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_106_D09FCF95'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            q:step(3)
            me:push_achievement(ACHIEVEMENT_500, text('SCRIPT_NPC_106_96C2C521', id2npc(106):name()), 7, 1)
            ::NPC_106_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_106_7312046C', wildcat_name, wildcat_name),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_106_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_106_A599229D', text('MAP_NAME_976'), id2item(10112):name(), wildcat_name),
                { prev = true, next = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_106_0005
            end
            return
        end

        if step == 3 then
            if not me:has_items(REQUIRED_ITEMS) then
                me:dialog(npc, text('SCRIPT_NPC_106_6C36C6B0', text('MAP_NAME_976'), id2item(10112):name()),
                    { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_106_ABD9AC5C'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = REQUIRED_ITEMS },
                { ['item'] = { [REWARD_500] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_106_6C36C6B0', text('MAP_NAME_976'), id2item(10112):name()),
                    { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', name2item(REWARD_500):name()),
                    { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(ACHIEVEMENT_500, text('SCRIPT_NPC_106_0B82342F', text('MAP_NAME_976')), 7, 1)
            btn = me:dialog(npc, text('SCRIPT_NPC_106_31383587'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_106_74686C99'), { prev = false, next = false })
    end
}
