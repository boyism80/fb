-- npc: 장안성장군
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_HWANGBIYEON)

        if q == nil then
            ::NPC_231_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_231_6301DB9F'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_231_0002::
            local sel, lb = me:list(npc, text('SCRIPT_NPC_231_01227760'), { text('SCRIPT_NPC_231_9CAE4D19'), text('SCRIPT_NPC_231_21BFD31E') },
                { prev = true })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if lb == DIALOG_RESULT.PREV then
                goto NPC_231_0001
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_231_4A732392'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            ::NPC_231_0003::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_231_92CDFC04'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_231_0002
            end
            ::NPC_231_0004::
            sel, lb = me:list(npc, text('SCRIPT_NPC_231_CF8FBD9E'),
                { text('SCRIPT_NPC_231_A99C50DD'), text('SCRIPT_NPC_231_E091AF08') }, { prev = true })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if lb == DIALOG_RESULT.PREV then
                goto NPC_231_0003
            end
            if sel ~= 1 then
                return
            end
            ::NPC_231_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_231_B621BA98'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_231_0004
            end
            ::NPC_231_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_231_C52ADB12'), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_231_0005
            end
            ::NPC_231_0007::
            sel, lb = me:list(npc, text('SCRIPT_NPC_231_1A5C49FB'),
                { text('SCRIPT_NPC_231_D1E12A8F'), text('SCRIPT_NPC_231_0A4CB504') }, { prev = true })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if lb == DIALOG_RESULT.PREV then
                goto NPC_231_0006
            end
            if sel ~= 1 then
                return
            end
            ::NPC_231_0008::
            btn = me:dialog(npc, text('SCRIPT_NPC_231_76E8DDFE'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_231_0007
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_231_14E8242E'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q = me:start_quest(quest.QUEST_HWANGBIYEON)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(39, text('SCRIPT_NPC_231_AF2EDDB4'), 7, 2)
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_231_008E0E21'), { prev = false, next = false })
            return
        end

        if q:step() >= 1 and q:step() <= 3 then
            me:dialog(npc, text('SCRIPT_NPC_231_2A54EFD1'), { prev = false, next = false })
            return
        end

        if q:step() == 4 then
            local sel, lb = me:list(npc, text('SCRIPT_NPC_231_0967695D'), { text('SCRIPT_NPC_231_E037C6BE'), text('SCRIPT_NPC_231_C7E7AE15') }, { prev = false })
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            if not me:has_items('황비연의머리띠', 1) then
                me:dialog(npc, text('SCRIPT_NPC_231_82892059'), { prev = false, next = false })
                return
            end
            ::NPC_231_0010::
            local btn = me:dialog(npc, text('SCRIPT_NPC_231_045F597E'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc,
                text('SCRIPT_NPC_231_02F5C487'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_231_0010
            end
            local code = me:exchange({ ['item'] = { ['황비연의머리띠'] = 1 } },
                { ['money'] = 100000 }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_231_DADE63D7', id2item(20254):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_159_6629806A'), { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(39, text('SCRIPT_NPC_231_5CB32707'), 7, 2)
            return
        end
    end
}
