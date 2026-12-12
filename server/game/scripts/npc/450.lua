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
        me:dialog(npc, text('SCRIPT_NPC_450_F3EB1B09'), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_450_B0F05AAB'), { prev = false, next = false })
        return
    end
    set_cooldown(me)
    me:dialog(npc, text('SCRIPT_NPC_450_1E6C0905', reward_name),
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
            me:dialog(npc, text('SCRIPT_NPC_450_08FE4083', hour, min),
                { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_450_F00A1643', me:name()),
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
        btn = me:dialog(npc, text('SCRIPT_NPC_450_4123E86E'),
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
        btn = me:dialog(npc, text('SCRIPT_NPC_450_845F9ACA'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_450_0021
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local opts = {
            text('SCRIPT_NPC_450_6E288D83'),
            text('SCRIPT_NPC_450_9FB81B5B'),
            text('SCRIPT_NPC_450_2E0237A7'),
            text('SCRIPT_NPC_450_6F1A068A'),
        }
        sel, list_btn = me:list(npc, text('SCRIPT_NPC_450_5BB3368C'), opts, { prev = false })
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
            local map_name = (map and map:model()) and map:model():name() or "이곳"
            local btn = me:dialog(npc, text('SCRIPT_NPC_450_736548ED', map_name),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_450_52D92851'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_450_9A6DD28B'),
                { prev = false, next = false })
            return
        end
    end
}
