-- npc: 미궁무기장인
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local d = me:dialog(npc, text('SCRIPT_NPC_307_86D8B4F8', id2item(36):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_307_B67913C2', id2item(20174):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_307_35AF35A9', id2item(8013):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        local sel, btn = me:list(npc, text('SCRIPT_NPC_307_3B01689F', id2item(20174):name()), {
            text('SCRIPT_NPC_307_2D8FD87D', id2item(20174):name()),
            text('SCRIPT_NPC_307_2D8FD87D', id2item(8013):name()),
            text('SCRIPT_NPC_307_F20DBE57', id2item(20174):name()),
            text('SCRIPT_NPC_307_057C6A7E'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            local code = me:exchange({ ['item'] = { ["작약주"] = 1 } },
                { ['item'] = { ["방천화극"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_307_E10B008C'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_307_B75D700B', id2item(36):name()), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_307_5E42132D', id2item(20174):name(), id2item(36):name()), { prev = false, next = false })
            return
        end

        if sel == 2 then
            local code = me:exchange({ ['item'] = { ["신작약주"] = 1 } },
                { ['item'] = { ["전사방천화극"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_307_E10B008C'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_307_B75D700B', id2item(501):name()), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_307_5E42132D', id2item(8013):name(), id2item(36):name()),
                { prev = false, next = false })
            return
        end

        if sel == 3 then
            me:dialog(npc, text('SCRIPT_NPC_274_149F9241'), { prev = false, next = false })
            return
        end

        if sel == 4 then
            local q = me:quest(quest.QUEST_CIDEQUEST)
            local pn = (q and q:progress()) or 0
            if pn == 2 then
                local l1, b1 = me:list(npc, " ", { text('SCRIPT_NPC_307_3A81332F'), text('SCRIPT_NPC_307_3386E709') }, { prev = false })
                if b1 == DIALOG_RESULT.QUIT then
                    return
                end
                local l2, b2 = me:list(npc, text('SCRIPT_NPC_307_1D0E4853'),
                    { text('SCRIPT_NPC_307_3E1DA7F8', id2npc(159):name()), text('SCRIPT_NPC_307_ADAAF0D8'), text('SCRIPT_NPC_307_6D15782A') },
                    { prev = false })
                if b2 == DIALOG_RESULT.QUIT then
                    return
                end
                local l3, b3 = me:list(npc, text('SCRIPT_NPC_307_C35F04DE'), { "..." }, { prev = false })
                if b3 == DIALOG_RESULT.QUIT then
                    return
                end
                if me:mkitem("용궁의보물", 1) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_307_B75D700B', id2item(14224):name()), { prev = false, next = false })
                    return
                end
                if q == nil then
                    q = me:start_quest(quest.QUEST_CIDEQUEST)
                    if q == nil then
                        return
                    end
                end
                if q then
                    q:step(2)
                    q:progress(3)
                end
                me:dialog(npc, text('SCRIPT_NPC_307_363B3245'), { prev = false, next = false })
                return
            end
            if pn >= 3 then
                if q:step() == 2 and not me:has_items("용궁의보물", 1) then
                    if me:mkitem("용궁의보물", 1) == nil then
                        me:dialog(npc, text('SCRIPT_NPC_307_B75D700B', id2item(14224):name()), { prev = false, next = false })
                        return
                    end
                    me:dialog(npc, text('SCRIPT_NPC_307_C56B38F5'), { prev = false, next = false })
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_307_0DACC698'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_307_2891800A'), { prev = false, next = false })
        end
    end
}
