-- npc: 준준
local quest = require('lib.quest')
local npc_lib = require('lib.npc')

local DIARY_TOTEM_COUNT = 5

local function diary_totem_cost(me, totem_names)
    local cost = {}
    local remain = DIARY_TOTEM_COUNT
    for _, name in ipairs(totem_names) do
        local take = math.min(npc_lib.count_item_by_name(me, name), remain)
        if take > 0 then
            cost[name] = take
            remain = remain - take
        end
    end
    if remain > 0 then
        return nil
    end
    return cost
end

local function cultural_property_quest(me, npc)
    local totem_names = { '번개의토템', '바람의토템', '대지의토템', '화염의토템' }
    local reward_at = { 5, 10, 15 }
    local reward_items = { '선장의일기5', '반룡곤', '가시나무봉' }

    local q = me:quest(quest.QUEST_JUNJUN)
    local lighthouse = me:quest(quest.QUEST_LIGHTHOUSE)

    if q == nil then
        if lighthouse == nil or lighthouse:completed() or lighthouse:step() ~= 5 then
            me:dialog(npc, '....', { prev = false, next = false })
            return
        end
        ::NPC_115_0001::
        local button = me:dialog(npc,
            '외부와 교류를 시작하면서 가장 힘든 게 뭔지 아나? 내부의 적과 싸우는 것이야. 요즘 우리의 소중한 문화재를 파내서 팔아먹는 비류배들이 있어서 말이야, 막을 방법이 없어 골치가 아프다~ 휴우~',
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_115_0002::
        local selected, list_btn = me:list(npc,
            text('SCRIPT_NPC_115_090A07F0'),
            { '네, 구해 보겠습니다.', '글쎄요...' }, { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_115_0001
        end
        if selected ~= 1 then
            return
        end
        q = me:start_quest(quest.QUEST_JUNJUN)
        if q == nil then
            me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
            return
        end
        q:progress(0)
        ::NPC_115_0003::
        local last_btn = me:dialog(npc,
            text('SCRIPT_NPC_115_D5EF1489'),
            { prev = false, next = false })
        if last_btn == DIALOG_RESULT.QUIT then
            return
        end
        return
    end

    if q:step() >= 1 and lighthouse ~= nil and not lighthouse:completed() then
        local cost = diary_totem_cost(me, totem_names)
        if cost ~= nil then
            if npc_lib.reissue_quest_item(me, npc, '선장의일기5', cost, '토템 다섯 개를') then
                return
            end
        elseif not me:has_items('선장의일기5', 1) then
            local button = me:dialog(npc, text('SCRIPT_NPC_115_47F10C58'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        end
    end

    if q:completed() then
        me:dialog(npc, text('SCRIPT_NPC_115_AF2A02EC'), { prev = false, next = false })
        return
    end

    local selected = me:list(npc, text('SCRIPT_NPC_115_7BA41367'), { text('SCRIPT_NPC_115_7FAE6495'), text('SCRIPT_NPC_115_DD846FD9'), text('SCRIPT_NPC_115_F4B89932') })
    if selected == nil then
        return
    end

    if selected == 1 then
        local totem_sel = me:list(npc, text('SCRIPT_NPC_115_A5B2AADF'),
            { text('SCRIPT_NPC_115_846D4486'), text('SCRIPT_NPC_115_769D21EB'), text('SCRIPT_NPC_115_30A7113C'), text('SCRIPT_NPC_115_D7228761') })
        if totem_sel == nil or totem_sel < 1 or totem_sel > #totem_names then
            return
        end
        local item_name = totem_names[totem_sel]
        if not me:has_items(item_name, 1) then
            me:dialog(npc, text('SCRIPT_NPC_115_B367BFED', item_name), { prev = false, next = false })
            return
        end
        if not me:rmitem(item_name, 1, ITEM_DELETE_TYPE.GIVE) then
            me:dialog(npc, text('SCRIPT_NPC_115_B367BFED', item_name), { prev = false, next = false })
            return
        end
        q:inc_progress(1)
        me:push_achievement(33, text('SCRIPT_NPC_115_9821C64E', q:progress()), 7, 1)
        me:dialog(npc, text('SCRIPT_NPC_115_04EBAA5A'), { prev = false, next = false })
        return
    end

    if selected == 2 then
        local progress = q:progress()
        local step = q:step()
        local next_tier = nil
        for i = 1, #reward_at do
            if progress >= reward_at[i] and step < i then
                next_tier = i
                break
            end
        end
        if next_tier == nil then
            me:dialog(npc, text('SCRIPT_NPC_115_07478CBB'), { prev = false, next = false })
            return
        end
        local reward_name = reward_items[next_tier]
        if me:mkitem(reward_name, 1) == nil then
            me:dialog(npc, text('SCRIPT_NPC_113_73BF16CB', reward_name),
                { prev = false, next = false })
            return
        end
        q:step(next_tier)
        if next_tier == 3 then
            q:complete()
            if lighthouse ~= nil and not lighthouse:completed() then
                lighthouse:step(6)
            end
            me:push_achievement(32, text('SCRIPT_NPC_115_8C489B8B'), 7, 1)
        end
        me:dialog(npc, text('SCRIPT_NPC_115_04EBAA5A'), { prev = false, next = false })
        return
    end
end

return {
    on_click = function(me, npc)
        local selected, button = me:pursuit(npc, '안녕하세요. 어떻게 오셨나요?', { '문화재보호공무원', '환상의섬에 나타난 괴물' })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if selected == 1 then
            cultural_property_quest(me, npc)
        end
    end
}
