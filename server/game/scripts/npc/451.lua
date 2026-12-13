-- npc: 일본전설대장장이
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local CLASS_TO_WEAPON = {
            [CLASS.WARRIOR] = "진월신검",
            [CLASS.ROGUE]   = "청월기창",
            [CLASS.MAGE]    = "황화곤봉",
            [CLASS.POET]    = "적화접선",
        }
        local weapon_name = CLASS_TO_WEAPON[me:class()]
        if weapon_name == nil then
            local button = me:dialog(npc, text('SCRIPT_NPC_451_FDE7A5F3'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        local function get_equipped_weapon_name()
            local w = me:weapon()
            if w == nil or w:model() == nil then
                return nil
            end
            return w:model():name()
        end

        local q = me:quest(quest.QUEST_JAPAN_LEGEND_WEAPON)
        local first_visit = (q == nil or q:step() == 0)

        if first_visit then
            if get_equipped_weapon_name() ~= weapon_name then
                local button = me:dialog(npc, text('SCRIPT_NPC_451_FDE7A5F3'), { prev = false, next = false })
                if button == DIALOG_RESULT.QUIT then
                    return
                end
                return
            end
            local button = me:dialog(npc, text('SCRIPT_NPC_451_AB6D07A1'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_451_81A98D81', name2item(weapon_name):name()),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_451_4899B7D5'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            local sel, btn = me:list(npc,
                text('SCRIPT_NPC_451_EE0DB9FF'),
                { text('SCRIPT_NPC_451_DACFCCB1'), text('SCRIPT_NPC_451_BAF25DEE') }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 2 then
                local b = me:dialog(npc, text('SCRIPT_NPC_451_CE65DFFF'), { prev = false, next = false })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_451_67A7B13D', id2item(20092):name(), id2item(20067):name()), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_451_665978C9'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc,
                text('SCRIPT_NPC_451_A490E0EC', id2item(20092):name(), id2item(20092):name()),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_451_A349F283'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_JAPAN_LEGEND_WEAPON)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                    return
                end
            end
            if q ~= nil then
                q:step(1)
            end
            return
        end

        local button = me:dialog(npc, text('SCRIPT_NPC_451_BB1105A2'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        local sel, btn = me:list(npc, text('SCRIPT_NPC_451_C113FDEB', id2item(20092):name(), id2item(20067):name()),
            { text('SCRIPT_NPC_451_A6CC6AA5'), text('SCRIPT_NPC_185_EBCE0BC4') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 2 then
            local b = me:dialog(npc, text('SCRIPT_NPC_451_37B9B107'), { prev = false, next = false })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        if not me:has_items("금강석", 1) then
            me:dialog(npc, text('SCRIPT_NPC_451_C51A9AD5', id2item(20092):name()), { prev = false, next = false })
            return
        end
        if not me:has_items("낡은망치", 1) then
            me:dialog(npc, text('SCRIPT_NPC_451_13909DD7'), { prev = false, next = false })
            return
        end

        if get_equipped_weapon_name() ~= weapon_name then
            me:dialog(npc, text('SCRIPT_NPC_451_1C460CD1'), { prev = false, next = false })
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_451_33F56360', id2item(20092):name(), id2item(20067):name()), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_451_0002::
        local list_sel, list_btn = me:list(npc, text('SCRIPT_NPC_451_43C15396'), {
            text('SCRIPT_NPC_451_753A4F7F', id2item(173):name()),
            text('SCRIPT_NPC_451_753A4F7F', id2item(172):name()),
            text('SCRIPT_NPC_451_753A4F7F', id2item(171):name()),
            text('SCRIPT_NPC_451_753A4F7F', id2item(170):name()),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        local weapon_cur = weapon_name
        local weapon_new
        if list_sel == 1 then
            weapon_cur = "진월신검"
            weapon_new = "진일신검"
        elseif list_sel == 2 then
            weapon_cur = "청월기창"
            weapon_new = "청일기창"
        elseif list_sel == 3 then
            weapon_cur = "황화곤봉"
            weapon_new = "황염곤봉"
        else
            weapon_cur = "적화접선"
            weapon_new = "적염곤봉"
        end

        if get_equipped_weapon_name() ~= weapon_cur then
            me:dialog(npc, text('SCRIPT_NPC_451_39B045FD'), { prev = false, next = false })
            return
        end

        ::NPC_451_0003::
        button = me:dialog(npc,
            text('SCRIPT_NPC_451_553B7235'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_451_0002
        end
        button = me:dialog(npc, text('SCRIPT_NPC_451_D9593328'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_451_DD41EF83'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_451_5A0E5BE5'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_451_2DF3ABDE'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if get_equipped_weapon_name() ~= weapon_cur then
            me:dialog(npc, text('SCRIPT_NPC_451_39B045FD'), { prev = false, next = false })
            return
        end

        if not me:has_items("금강석", 1) or not me:has_items("낡은망치", 1) then
            me:dialog(npc, text('SCRIPT_NPC_451_2557313D', id2item(20092):name(), id2item(20067):name()), { prev = false, next = false })
            return
        end
        local unequipped = me:equipment_off(EQUIPMENT_PARTS.WEAPON)
        if unequipped == nil then
            me:dialog(npc, text('SCRIPT_NPC_451_CF58909E'), { prev = false, next = false })
            return
        end
        local code = me:exchange({ ['item'] = { ["낡은망치"] = 1, ["금강석"] = 1, [unequipped] = 1 } },
            { ['item'] = { [weapon_new] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_451_1A51BB74', id2item(20067):name(), id2item(20092):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_451_4C2C4F56'), { prev = false, next = false })
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_451_0600134B', name2item(weapon_cur):name(), name2item(weapon_new):name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_451_B593FCBB'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
