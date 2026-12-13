-- npc: 배심원투표도우미
local quest = require('lib.quest')
local server = require('lib.server')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JURY)

        if q ~= nil and q:step() == 1 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_339_C03C10A5'), {
                text('SCRIPT_NPC_339_6E407566'),
                text('SCRIPT_NPC_339_61CB9BC2'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                local btn = me:dialog(npc, text('SCRIPT_NPC_339_56B5F46A'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:has_items("노란비서", 1) then
                    me:dialog(npc, text('SCRIPT_NPC_338_181E6719', id2item(4000):name()), { prev = false, next = false })
                    return
                end
                if server.warp_to_return_map(me, server.item_cost('scripts/npc/339.lua', "노란비서")) ~= true then
                    me:dialog(npc, text('SCRIPT_NPC_338_1562EA1A'), { prev = false, next = false })
                end
            elseif sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_339_0507E726'), { prev = false, next = false })
            end
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_339_9D2C987F', id2npc(339):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_339_189E9CCD'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_339_9A99EFC6'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_339_BD61E7FC'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_339_16B3EA53'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_339_54CF9B62'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_339_E74869E7'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_339_7AF0CCD3'), {
            text('SCRIPT_NPC_339_5FC6F3ED'),
            text('SCRIPT_NPC_339_038A5364'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_339_944A108C'),
                { prev = false, next = false })
            return
        end

        btn = me:dialog(npc, text('SCRIPT_NPC_339_5270671F'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_339_36D6249A'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local vote_sel, vote_btn = me:list(npc, text('SCRIPT_NPC_339_455CB7A4'), {
            text('SCRIPT_NPC_339_47C8B7E7'),
            text('SCRIPT_NPC_339_820C3B4C'),
            text('SCRIPT_NPC_339_A0E0B0A5'),
        }, { prev = false })
        if vote_btn == DIALOG_RESULT.QUIT then
            return
        end
        if q == nil then
            q = me:start_quest(quest.QUEST_JURY)
            if q == nil then
                return
            end
        end
        if q then
            q:step(1)
        end
        me:dialog(npc, text('SCRIPT_NPC_339_43E6A14C'), { prev = false, next = false })
    end,

    on_before_warp = function(me, name)
        if not server.pay_item(me, name) then
            return false
        end
        local q = me:quest(quest.QUEST_JURY)
        if q ~= nil then
            q:step(0)
        end
        return true
    end,
}
