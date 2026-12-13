-- npc: 피리부는소년
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_PAMASPIRI)
        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_489_612B0A34'), { prev = false, next = false })
            return
        end
        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_489_A747E0DD'), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step == 1 then
            ::NPC_489_0001::
            local sel, btn = me:list(npc, text('SCRIPT_NPC_489_612B0A34'),
                { text('SCRIPT_NPC_489_76A08AB9'), text('SCRIPT_NPC_489_7AABD3C9') }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel == 2 then
                return
            end

            ::NPC_489_0002::
            sel, btn = me:list(npc, text('SCRIPT_NPC_489_55B3903C'),
                { text('SCRIPT_NPC_489_D7A727D6'), text('SCRIPT_NPC_489_D60FB062') }, { prev = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_489_0001
            end
            if sel == nil or sel == 2 then
                return
            end

            ::NPC_489_0003::
            sel, btn = me:list(npc, text('SCRIPT_NPC_489_2AC1C90B'), { text('SCRIPT_NPC_489_BAC261CC'), text('SCRIPT_NPC_489_17D1576B') },
                { prev = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_489_0002
            end
            if sel == nil or sel == 2 then
                return
            end

            ::NPC_489_0004::
            local button = me:dialog(npc, text('SCRIPT_NPC_489_E5B0E0C0'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_489_0003
            end

            q:step(2)
            me:push_achievement(48, text('SCRIPT_NPC_489_6B45A4C4'), 7, 1)

            ::NPC_489_0005::
            button = me:dialog(npc, text('SCRIPT_NPC_489_6026A47F'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_489_0006::
            me:dialog(npc,
                text('SCRIPT_NPC_489_02396F90'),
                { prev = false, next = false })
            return
        end

        if step == 2 then
            me:dialog(npc, text('SCRIPT_NPC_489_76A03832'), { prev = false, next = false })
            return
        end

        if step == 3 then
            if not me:has_items("꿀사탕", 1) then
                me:dialog(npc, text('SCRIPT_NPC_489_76A03832'), { prev = false, next = false })
                return
            end

            ::NPC_489_0007::
            local sel, btn = me:list(npc, text('SCRIPT_NPC_489_113A3B06'), { text('SCRIPT_NPC_489_0D04DF85'), text('SCRIPT_NPC_489_20EF2986') },
                { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_489_09F8D817'), { prev = false, next = false })
                return
            end

            local code = me:exchange({ ['item'] = { ["꿀사탕"] = 1 } },
                { ['item'] = { ["파마의피리"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_489_76A03832'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_235_E44C598C'), { prev = false, next = false })
                return
            end

            q:step(4)
            me:push_achievement(48, text('SCRIPT_NPC_489_90F8548D'), 7, 1)

            ::NPC_489_0008::
            local button = me:dialog(npc, text('SCRIPT_NPC_489_6E7E2018'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            me:dialog(npc, text('SCRIPT_NPC_489_629FC4A4'), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_489_A747E0DD'), { prev = false, next = false })
    end
}
