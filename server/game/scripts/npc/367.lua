-- npc: 고대유물연구가
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_ANCIENT_RELIC = 567
local BEAD_OPTIONS = {
    { "갈색구슬조각", "고대금속결정'양" },
    { "자색구슬조각", "고대금속결정'양" },
    { "청색구슬조각", "고대금속결정'음" },
    { "녹색구슬조각", "고대금속결정'음" },
}

local function run_decline(me, npc)
    me:dialog(npc, text('SCRIPT_NPC_367_13F4C437'), { prev = false, next = false })
end

local function run_quest_accept(me, npc)
    ::NPC_367_0010::
    local btn = me:dialog(npc, text('SCRIPT_NPC_367_2BB15635'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_367_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_367_275F2226'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_367_0010
    end
    ::NPC_367_0012::
    btn = me:dialog(npc, text('SCRIPT_NPC_367_2A696FDB'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_367_0011
    end
    ::NPC_367_0013::
    btn = me:dialog(npc, text('SCRIPT_NPC_367_4963BB04'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_367_0012
    end
    ::NPC_367_0014::
    btn = me:dialog(npc, text('SCRIPT_NPC_367_51FD11E3'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_367_0013
    end
    ::NPC_367_0015::
    btn = me:dialog(npc, text('SCRIPT_NPC_367_26C77433'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_367_0014
    end
    local q = me:start_quest(quest.QUEST_ANCIENT_RELIC)
    if q == nil then
        me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
        return
    end
    me:push_achievement(ACHIEVEMENT_ANCIENT_RELIC, text('SCRIPT_NPC_367_21089ED2'), 7, 16)
end

local function run_bead_exchange(me, npc)
    ::NPC_367_0020::
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_367_AAD16F98'), {
        text('SCRIPT_NPC_367_B0361AEA'),
        text('SCRIPT_NPC_367_A85FADD0')
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_367_9D3CFB19'), { prev = false, next = false })
        return
    end
    if sel ~= 1 then
        return
    end

    ::NPC_367_0021::
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_367_274B7913'), {
        text('SCRIPT_NPC_367_5D6C268E', id2item(10034):name()),
        text('SCRIPT_NPC_367_5D6C268E', id2item(20172):name()),
        text('SCRIPT_NPC_367_5D6C268E', id2item(20200):name()),
        text('SCRIPT_NPC_367_5D6C268E', id2item(20099):name())
    }, { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_367_0020
    end
    if sel == nil or sel < 1 or sel > 4 then
        return
    end
    local bead_item = BEAD_OPTIONS[sel][1]
    local reward_item = BEAD_OPTIONS[sel][2]
    local prompt = text('SCRIPT_NPC_367_23C6B946', name2item(bead_item):name(), name2item(reward_item):name())
    local var = me:input(npc, prompt)
    if var == nil or var == "" then
        return
    end
    local count = math.tointeger(tonumber(var))
    if count == nil or count < 1 or count > 65535 then
        return
    end
    if not me:has_items(bead_item, count) then
        local btn = me:dialog(npc, text('SCRIPT_NPC_367_08F1DA3F', name2item(bead_item):name(), name2item(bead_item):name()),
            { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        return
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_367_B2814EF6'), { prev = false, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local reward_count = 0
    for _ = 1, count do
        if math.random(1, 100) <= 66 then
            reward_count = reward_count + 1
        end
    end
    local reward = (reward_count > 0) and { ['item'] = { [reward_item] = reward_count } } or nil
    local code = me:exchange({ ['item'] = { [bead_item] = count } },
        reward
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_367_08F1DA3F', name2item(bead_item):name(), name2item(bead_item):name()), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_367_35E82228', name2item(reward_item):name()),
            { prev = false, next = false })
        return
    end
    me:push_achievement(ACHIEVEMENT_ANCIENT_RELIC, text('SCRIPT_NPC_367_297A74DE'), 7, 16)
    me:dialog(npc, text('SCRIPT_NPC_367_8694912D'), { prev = false, next = false })
end

local function run_help_excavation(me, npc)
    local q = me:quest(quest.QUEST_ANCIENT_RELIC)
    if q == nil then
        run_quest_accept(me, npc)
        return
    end
    run_bead_exchange(me, npc)
end

local function run_intro_and_list(me, npc)
    ::NPC_367_0000::
    local btn = me:dialog(npc,
        text('SCRIPT_NPC_367_3EC896A0'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_367_0001::
    btn = me:dialog(npc, text('SCRIPT_NPC_367_3CC43C35'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_367_0000
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_367_EFFB96CA'), {
        text('SCRIPT_NPC_367_CA62DB2A'),
        text('SCRIPT_NPC_367_F2FBC4D1')
    }, { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_367_0001
    end
    if sel == 1 then
        run_help_excavation(me, npc)
        return
    end
    if sel == 2 then
        run_decline(me, npc)
        return
    end
end

return {
    on_click = function(me, npc)
        run_intro_and_list(me, npc)
    end
}
