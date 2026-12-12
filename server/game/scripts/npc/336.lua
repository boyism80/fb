-- npc: 톨루이
local quest = require('lib.quest')
local enum = require('lib.enum')
local DOTOL_NAMES = {
    "황도톨", "적도톨", "연녹도톨", "녹도톨", "청도톨", "회도톨", "갈도톨", "연갈도톨",
    "연자도톨", "자도톨", "연청도톨", "황금도톨", "황왕도톨", "적왕도톨", "연녹왕도톨", "녹왕도톨",
    "청왕도톨", "회왕도톨", "갈왕도톨", "연갈왕도톨", "연자왕도톨", "자왕도톨", "연청왕도톨", "황금왕도톨",
}

local DOTOL_PRICE = 1000

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_336_8F4FEF97'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local now = datetime()
        local day = now.day
        local today = string.format('%04d-%02d-%02d', now.year, now.month, now.day)
        if day >= 1 and day <= 24 then
            ::NPC_336_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_336_F2497FD8'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_336_0002::
            btn = me:dialog(npc,
                "매달 1일부터 24일간 24개의 도톨을 종류별로 판매하고 있고,\n\n만약 놓치신 색도톨이 있다면 25일부터 26일 2일동안은 5만전을 주시면 원하는 색상의 도톨 한개를 구입하실 수 있습니다.",
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_336_0001
            end

            local q = me:quest(quest.QUEST_TOLUI_DAY)
            if q and q:param() == today then
                me:dialog(npc, text('SCRIPT_NPC_336_CB737AAA'), { prev = false, next = false })
                return
            end

            local item_name = DOTOL_NAMES[day]
            if not item_name then
                me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_336_9C6A3643', item_name, item_name),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(npc,
                text('SCRIPT_NPC_336_2A503E5D', item_name, item_name), { "예", "아니오" },
                { prev = false })
            if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            if me:has_items(item_name, 1) then
                me:dialog(npc,
                    text('SCRIPT_NPC_336_56221F23', item_name, item_name),
                    { prev = false, next = false })
                return
            end
            if me:money() < DOTOL_PRICE then
                me:dialog(npc, text('SCRIPT_NPC_336_B73AA5FA'), { prev = false, next = false })
                return
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_TOLUI_DAY)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                    return
                end
            end
            local code = me:exchange({ ['money'] = DOTOL_PRICE }, { ['item'] = { [item_name] = 1 } })
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_336_B73AA5FA'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_336_BFBE3D21', item_name),
                    { prev = false, next = false })
                return
            end
            if q then
                q:param(today)
            end
            me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_9FB0030C', item_name), { prev = false, next = false })
            return
        end

        if day == 25 or day == 26 then
            me:dialog(npc, text('SCRIPT_NPC_336_C94BDB09'),
                { prev = false, next = false })
            return
        end

        local has_all = true
        for i = 1, 24 do
            if not me:has_items(DOTOL_NAMES[i], 1) then
                has_all = false
                break
            end
        end
        if not has_all then
            local btn = me:dialog(npc, text('SCRIPT_NPC_336_C3245E0C'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_336_A0E2891F'), { prev = false, next = false })
            return
        end
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_336_590C0894'), { text('MESSAGE_YES'), text('MESSAGE_NO') },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end
        local cost_items = {}
        for i = 1, 24 do
            cost_items[DOTOL_NAMES[i]] = 1
        end
        local code = me:exchange({ ['item'] = cost_items },
            { ['item'] = { ["칠지도"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_336_977F9BF7'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_336_7ADDD225'), { prev = false, next = false })
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_336_E21FD13B'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_336_B0476648'),
            { prev = false, next = false })
    end
}
