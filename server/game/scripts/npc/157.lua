-- npc: 무달
local quest = require('lib.quest')
local enum = require('lib.enum')
local function do_jungki(me, npc)
    local q = me:quest(quest.QUEST_SHARK_WEAPON)
    if q == nil or q:step() < 4 then
        me:dialog(npc, text('SCRIPT_NPC_157_5975E405'), { prev = false, next = false })
        return
    end

    local step = q:step()
    if step == 4 then
        local sel = me:list(npc, text('SCRIPT_NPC_157_545A143B'), { text('SCRIPT_NPC_157_61308480') }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        if me:list(npc, text('SCRIPT_NPC_157_0E799EFB'), { '!!!' }, { prev = false }) ~= 1 then
            return
        end
        ::NPC_157_0000::
        if me:list(npc, text('SCRIPT_NPC_157_B7A843A8'), { text('SCRIPT_NPC_157_287AD66D'), text('SCRIPT_NPC_157_95728E41') }, { prev = false }) ~= 1 then
            return
        end
        ::NPC_157_0001::
        local d_btn = me:dialog(npc, text('SCRIPT_NPC_157_4E6D053F'), { prev = true, next = true })
        if d_btn == DIALOG_RESULT.QUIT then
            return
        end
        if d_btn == DIALOG_RESULT.PREV then
            goto NPC_157_0000
        end
        if me:dialog(npc, text('SCRIPT_NPC_157_3F7BD155', id2item(3072):name()), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
            return
        end
        if q then
            q:step(5)
        end
        me:push_achievement(24, text('SCRIPT_NPC_157_B3C9F1D9'), 7, 1)
        return
    end

    local steps = {
        { step_in = 5, item = '복어의심장', count = 30, next_msg = text('SCRIPT_NPC_157_950BE250', id2item(10121):name()), reward = '용궁의정기1', legend = text('SCRIPT_NPC_157_B81AF367') },
        { step_in = 6, item = '문어의심장', count = 30, next_msg = text('SCRIPT_NPC_157_950BE250', id2item(10177):name()), reward = '용궁의정기2', legend = text('SCRIPT_NPC_157_07693461') },
        { step_in = 7, item = '해마의심장', count = 30, next_msg = text('SCRIPT_NPC_157_950BE250', id2item(3059):name()), reward = '용궁의정기3', legend = text('SCRIPT_NPC_157_ADED027C') },
        { step_in = 8, item = '인어의심장', count = 30, next_msg = text('SCRIPT_NPC_157_950BE250', id2item(3066):name()), reward = '용궁의정기4', legend = text('SCRIPT_NPC_157_51091703') },
        { step_in = 9, item = '상어의심장', count = 30, next_msg = nil, reward = '용궁의정기5', legend = text('SCRIPT_NPC_157_BFF6BFBC') },
    }
    for _, s in ipairs(steps) do
        if step == s.step_in then
            local code = me:exchange({ ['item'] = { [s.item] = s.count } },
                { ['item'] = { [s.reward] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_157_968D4A7D', name2item(s.item):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_140_D1E90125', name2item(s.reward):name()),
                    { prev = false, next = false })
                return
            end
            if q then
                q:step(s.step_in + 1)
            end
            me:push_achievement(24, s.legend, 7, 1)
            if s.next_msg then
                me:dialog(npc, text('SCRIPT_NPC_157_30BA136A', s.next_msg), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_157_DF971FE9'), { prev = false, next = false })
            end
            return
        end
    end
    if step >= 10 then
        me:dialog(npc, '......', { prev = false, next = false })
    end
end

local function do_armor_infinite(me, npc)
    local price = 1000
    local pay_sel = me:list(npc, text('SCRIPT_NPC_157_FD82B07F', price, price),
        { text('MESSAGE_YES'), text('MESSAGE_NO') })
    if pay_sel == nil then
        return
    end
    if pay_sel ~= 1 then
        return
    end
    local money = me:money()
    if money < price then
        me:dialog(npc, text('MESSAGE_NOT_ENOUGH_MONEY'))
        return
    end
    local team_sel = me:list(npc, text('SCRIPT_NPC_157_85467DED'),
        { text('SCRIPT_NPC_157_638A10F8'), text('SCRIPT_NPC_157_7A5A7435'), text('SCRIPT_NPC_157_48938C9D'), text('SCRIPT_NPC_157_1A303ABC') })
    if team_sel == nil then
        return
    end
    if not me:consume({ ['money'] = price }) then
        me:dialog(npc, text('MESSAGE_NOT_ENOUGH_MONEY'))
        return
    end
    if team_sel == 1 then
        me:armor_color(10)
    elseif team_sel == 2 then
        me:armor_color(31)
    elseif team_sel == 3 then
        me:armor_color(17)
    elseif team_sel == 4 then
        me:armor_color(11)
    end
    ::NPC_157_0002::
    if me:dialog(npc, text('SCRIPT_NPC_157_0395B76D', price), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
        return
    end
    local last_btn = me:dialog(npc, text('SCRIPT_NPC_157_3AAD7C71'), { prev = true, next = false })
    if last_btn == DIALOG_RESULT.QUIT then
        return
    end
    if last_btn == DIALOG_RESULT.PREV then
        goto NPC_157_0002
    end
end

local function do_armor_normal(me, npc)
    local sel = me:list(npc, text('SCRIPT_NPC_157_BFB8B15E'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
    if sel == nil then
        return
    end
    if sel ~= 1 then
        return
    end
    me:armor_color(nil)
    me:dialog(npc, text('SCRIPT_NPC_157_3F220726'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local selected, button = me:pursuit(npc, text('SCRIPT_NPC_157_4F604C01'),
            { text('SCRIPT_NPC_157_44498C1E'), text('SCRIPT_NPC_157_924540E1'), text('SCRIPT_NPC_157_A82A4FF9') })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if selected == 1 then
            do_jungki(me, npc)
            return
        end
        if selected == 2 then
            do_armor_infinite(me, npc)
            return
        end
        if selected == 3 then
            do_armor_normal(me, npc)
            return
        end
    end
}
