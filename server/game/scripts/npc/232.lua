-- npc: 상해주민

local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_HWANGBIYEON)

        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_232_717B7DA3'), { prev = false, next = false })
            return
        end

        if q:step() == 0 then
            me:dialog(npc, text('SCRIPT_NPC_232_717B7DA3'), { prev = false, next = false })
            return
        end

        if q:step() == 1 then
            ::NPC_232_0000::
            local sel, lb = me:list(npc, text('SCRIPT_NPC_232_401224D7'),
                { text('SCRIPT_NPC_232_39F53FD7'), text('SCRIPT_NPC_232_49DAA39A') }, { prev = false })
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_232_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_232_B4E5C582'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0000
            end
            ::NPC_232_0002::
            sel, lb = me:list(npc, text('SCRIPT_NPC_232_354ED2F5'), { text('SCRIPT_NPC_232_A83E03E8'), text('SCRIPT_NPC_232_58C6CE09') },
                { prev = true })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if lb == DIALOG_RESULT.PREV then
                goto NPC_232_0001
            end
            if sel == 1 then
                me:dialog(npc, text('SCRIPT_NPC_232_C21A9C20'), { prev = false, next = false })
                return
            end
            if sel ~= 2 then
                return
            end
            ::NPC_232_0003::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_232_8D74AA2C'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0002
            end
            ::NPC_232_0010::
            btn = me:dialog(npc, '......', { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0003
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_232_0011::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_232_BB810F9A'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0010
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_232_0012::
            btn = me:dialog(npc, text('SCRIPT_NPC_232_265E8C85'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0011
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            sel, lb = me:list(npc, text('SCRIPT_NPC_232_36E9137B'), { text('SCRIPT_NPC_232_B86F3E33'), text('SCRIPT_NPC_232_299D91B3') }, { prev = false })
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_232_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_232_4DA10BDB', id2item(20252):name(), text('MAP_NAME_976')),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0012
            end
            ::NPC_232_0021::
            btn = me:dialog(npc, text('SCRIPT_NPC_232_41B8AFF9'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0020
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem('노비문서', 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_232_51EBE817', id2item(20252):name()), { prev = false, next = false })
                return
            end
            q:step(2)
            me:push_achievement(39, text('SCRIPT_NPC_232_5BAC8558', text('MAP_NAME_976'), id2item(20252):name()), 7, 16)
            return
        end

        if q:step() == 2 then
            me:dialog(npc, text('SCRIPT_NPC_232_5650E66B', text('MAP_NAME_976')), { prev = false, next = false })
            return
        end

        if q:step() == 3 then
            if not me:has_items('보패', 1) then
                me:dialog(npc, text('SCRIPT_NPC_232_5650E66B', text('MAP_NAME_976')), { prev = false, next = false })
                return
            end
            ::NPC_232_0023::
            local sel, lb = me:list(npc, text('SCRIPT_NPC_232_34ACBFEB'), { text('SCRIPT_NPC_232_484E191F'), text('SCRIPT_NPC_231_C7E7AE15') }, { prev = false, wide = true })
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_232_0024::
            local btn = me:dialog(npc, text('SCRIPT_NPC_232_DBE6AEAB'), { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0023
            end
            ::NPC_232_0025::
            sel, lb = me:list(npc, text('SCRIPT_NPC_232_85564D70', id2npc(107):name()), { text('SCRIPT_NPC_232_FB7B7787') }, { prev = true, wide = true })
            if lb == DIALOG_RESULT.PREV then
                goto NPC_232_0024
            end
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_232_0026::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_232_90EA0094'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0025
            end
            ::NPC_232_0027::
            sel, lb = me:list(npc, text('SCRIPT_NPC_232_EA0A4810'), { text('SCRIPT_NPC_232_0AD04F8C') }, { prev = true, wide = true })
            if lb == DIALOG_RESULT.PREV then
                goto NPC_232_0026
            end
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_232_0028::
            sel, lb = me:list(npc, text('SCRIPT_NPC_232_75A5AB84'), { text('SCRIPT_NPC_232_358C9A2F') }, { prev = true, wide = true })
            if lb == DIALOG_RESULT.PREV then
                goto NPC_232_0027
            end
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_232_0029::
            sel, lb = me:list(npc, '......', { text('SCRIPT_NPC_232_0948143C') }, { prev = true, wide = true })
            if lb == DIALOG_RESULT.PREV then
                goto NPC_232_0028
            end
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_232_0030::
            sel, lb = me:list(npc, text('SCRIPT_NPC_232_E800EA09'),
                { text('SCRIPT_NPC_232_A8F4C05F') }, { prev = true, wide = true })
            if lb == DIALOG_RESULT.PREV then
                goto NPC_232_0029
            end
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_232_0031::
            btn = me:dialog(npc, text('SCRIPT_NPC_232_49529407'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0030
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_232_0032::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_232_9EFE6FD2'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0031
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_232_0033::
            btn = me:dialog(npc, text('SCRIPT_NPC_232_7D65CE21'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0032
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_232_9E9A7587'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_232_0033
            end
            local code = me:exchange({ ['item'] = { ['보패'] = 1 } },
                { ['item'] = { ['황비연의머리띠'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_232_6A1987A8'), { prev = false, next = false, wide = true })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_232_51EBE817', id2item(20254):name()), { prev = false, next = false })
                return
            end
            q:step(4)
            me:push_achievement(39, text('SCRIPT_NPC_232_1672F968', id2item(20254):name()), 7, 16)
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_232_717B7DA3'), { prev = false, next = false })
    end
}
