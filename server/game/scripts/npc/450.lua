-- npc: 북방나무꾼
local quest = require('lib.quest')
local enum = require('lib.enum')
local COOLDOWN_SEC = 82800

local function next_available(me)
    local q = me:quest(quest.QUEST_JANGAJI)
    if q == nil then
        return 0
    end
    local p = q:param()
    if p == nil or p == "" then
        return 0
    end
    return tonumber(p) or 0
end

local function set_cooldown(me)
    local now_ts = now()
    if not now_ts or now_ts <= 0 then
        return
    end
    local q = me:quest(quest.QUEST_JANGAJI)
    if q == nil then
        q = me:start_quest(quest.QUEST_JANGAJI)
        if q == nil then
            return
        end
    end
    if q then
        q:param(tostring(now_ts + COOLDOWN_SEC))
    end
end

local function do_exchange(me, npc, need_count, reward_name)
    local code = me:exchange({ ['item'] = { ["잔가지"] = need_count } },
        { ['item'] = { [reward_name] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_450_BE695C5E', id2item(14245):name()), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_450_B0F05AAB'), { prev = false, next = false })
        return
    end
    set_cooldown(me)
    me:dialog(npc, text('SCRIPT_NPC_450_895AF5F6', name2item(reward_name):name(), id2item(14245):name()),
        { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local now_ts = now()
        local next_ts = next_available(me)
        if now_ts and now_ts > 0 and next_ts > now_ts then
            local rem = next_ts - now_ts
            local hour = math.floor(rem / 3600)
            local min = math.floor((rem % 3600) / 60)
            me:dialog(npc, text('SCRIPT_NPC_450_3840A3A9', hour, min, id2item(14245):name()),
                { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_450_86DC6786', me:name(), id2npc(450):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_450_0010::
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_450_B49468FF'), { text('SCRIPT_NPC_450_EEE41E86'), text('SCRIPT_NPC_450_D4D4D1B1') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            me:dialog(npc, text('SCRIPT_NPC_450_BDF763F3'), { prev = false, next = false })
            return
        end
        if sel ~= 2 then
            return
        end

        ::NPC_450_0011::
        btn = me:dialog(npc, text('SCRIPT_NPC_450_31CE2030'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_450_0010
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_450_0020::
        btn = me:dialog(npc, text('SCRIPT_NPC_450_36C194E0', id2item(20027):name(), id2item(20023):name(), id2item(20025):name()),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_450_0011
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_450_0021::
        sel, list_btn = me:list(npc, text('SCRIPT_NPC_450_A1AF82C1'), { text('SCRIPT_NPC_450_67F30A97'), text('SCRIPT_NPC_450_6434FB7A') },
            { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_450_0020
        end
        if sel == 1 then
            me:dialog(npc, text('SCRIPT_NPC_450_BDF763F3'), { prev = false, next = false })
            return
        end
        if sel ~= 2 then
            return
        end

        btn = me:dialog(npc,
            text('SCRIPT_NPC_450_4A16D335'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_450_0030::
        btn = me:dialog(npc, text('SCRIPT_NPC_450_E6B484E9', id2item(14245):name(), id2item(14245):name()),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_450_0021
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local opts = {
            text('SCRIPT_NPC_450_F99CC43B', id2item(20027):name(), id2item(14245):name()),
            text('SCRIPT_NPC_450_A9405AD9', id2item(20023):name(), id2item(14245):name()),
            text('SCRIPT_NPC_450_F2ABA6E8', id2item(20025):name(), id2item(14245):name()),
            text('SCRIPT_NPC_450_0C9391D5', id2item(14245):name()),
        }
        sel, list_btn = me:list(npc, text('SCRIPT_NPC_450_3E1750A4', id2item(14245):name()), opts, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_450_0030
        end

        if sel == 1 then
            do_exchange(me, npc, 100, "백현목")
            return
        end
        if sel == 2 then
            do_exchange(me, npc, 200, "자현목")
            return
        end
        if sel == 3 then
            do_exchange(me, npc, 500, "노송의가지")
            return
        end
        if sel == 4 then
            local map = me:map()
            local map_name = (map and map:model()) and map:model():name() or text('SCRIPT_NPC_450_84F91335')
            local btn = me:dialog(npc, text('SCRIPT_NPC_450_5D747AF7', map_name, id2item(14245):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_450_B6657F89', id2item(14245):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_450_D21E54CC', id2item(14245):name()),
                { prev = false, next = false })
            return
        end
    end
}
