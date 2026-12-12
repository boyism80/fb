-- npc: 한빙장
local quest = require('lib.quest')
local enum = require('lib.enum')

local ITEM_ICE = '얼음'
local ITEM_ICE_SWORD = '얼음칼'
local ICE_SWORD_COST = 100
local ICE_SWORD_SUCCESS_CHANCE = 8

local AMBER_HELMET_COLORS = {
    { list_text = text('SCRIPT_NPC_156_07EF4220'), color = '황호박' },
    { list_text = text('SCRIPT_NPC_156_8734CE85'), color = '적호박' },
    { list_text = text('SCRIPT_NPC_156_22250D25'), color = '녹호박' },
    { list_text = text('SCRIPT_NPC_156_75343B2E'), color = '청호박' },
    { list_text = text('SCRIPT_NPC_156_DF3416B3'), color = '회호박' },
    { list_text = text('SCRIPT_NPC_156_2403D857'), color = '갈호박' },
    { list_text = text('SCRIPT_NPC_156_9EC29F4B'), color = '자호박' },
}

local LIGHT_AMBER_HELMET_COLORS = {
    { list_text = text('SCRIPT_NPC_156_5DFFC9F5'), color = '연녹호박' },
    { list_text = text('SCRIPT_NPC_156_C2FDF679'), color = '연청호박' },
    { list_text = text('SCRIPT_NPC_156_EEE665FA'), color = '연갈호박' },
    { list_text = text('SCRIPT_NPC_156_FF74B2C8'), color = '연자호박' },
}

local GOLD_AMBER_HELMET_COLORS = {
    { list_text = text('SCRIPT_NPC_156_E2061894'), color = '황금호박' },
}

local ITEM_IRON_DUST = '쇠가루'
local HELMET_IRON_DUST_COUNT = 2

local function run_ice_sword(me, npc)
    ::NPC_156_0002::
    local sel, btn = me:list(npc, text('SCRIPT_NPC_156_B99BD819'), {
        text('SCRIPT_NPC_156_3F65EE48'),
        text('SCRIPT_NPC_156_7FA64585'),
        text('SCRIPT_NPC_156_FD1F4D9E'),
    }, { prev = true })
    if btn == DIALOG_RESULT.QUIT then
        return false
    end
    if btn == DIALOG_RESULT.PREV then
        return true
    end
    if sel == nil then
        return false
    end
    if sel == 1 then
        me:dialog(npc, text('SCRIPT_NPC_156_61087482'),
            { prev = false, next = false })
        return true
    end
    if sel == 2 then
        if not me:has_items(ITEM_ICE, ICE_SWORD_COST) then
            me:dialog(npc, text('SCRIPT_NPC_156_2C28319F'), { prev = false, next = false })
            return true
        end
        btn = me:dialog(npc,
            text('SCRIPT_NPC_156_05D34400'),
            { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return false
        end

        local cost = { ['item'] = { [ITEM_ICE] = ICE_SWORD_COST } }
        local reward = nil
        if math.random(1, 10) <= ICE_SWORD_SUCCESS_CHANCE then
            reward = { ['item'] = { [ITEM_ICE_SWORD] = 1 } }
        end
        local code = me:exchange(cost, reward)
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_156_2C28319F'), { prev = false, next = false })
            return true
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_156_3AB24812'), { prev = false, next = false })
            return true
        end
        if reward == nil then
            me:dialog(npc, text('SCRIPT_NPC_156_CBE794FE'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_156_31294758'), { prev = false, next = false })
        end
        return true
    end
    if sel == 3 then
        me:dialog(npc, text('SCRIPT_NPC_156_AD75EBAA'), { prev = false, next = false })
        return true
    end
    return true
end

local function run_spirit_summon_shark_weapon(me, npc)
    local q_wr = me:quest(quest.QUEST_WATER_RING)
    if q_wr == nil or not q_wr:completed() then
        return
    end
    local q = me:quest(quest.QUEST_SHARK_WEAPON)
    if q == nil then
        return
    end
    local step = q:step()
    if step == 1 then
        local sel = me:list(npc, ' ', { text('SCRIPT_NPC_156_4A357C2E') }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        sel = me:list(npc, text('SCRIPT_NPC_156_39B477E6'), { '...' }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        sel = me:list(npc, text('SCRIPT_NPC_156_4BFF0AA5'), { text('SCRIPT_NPC_156_AF8FA0F3') }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        sel = me:list(npc, text('SCRIPT_NPC_156_8B250A8F'), { '...' }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        sel = me:list(npc, text('SCRIPT_NPC_156_7E7B73B2'), { '...' }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        sel = me:list(npc, text('SCRIPT_NPC_156_C63D0824'), { '!!!' }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        sel = me:list(npc, text('SCRIPT_NPC_156_0A76941F'), { text('SCRIPT_NPC_156_57483FC8'), text('SCRIPT_NPC_156_F585A88E') },
            { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        q:step(2)
        me:push_achievement(24, text('SCRIPT_NPC_156_07904026'), 7, 1)
        local btn = me:dialog(npc, text('SCRIPT_NPC_156_CBC8E851'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_156_27D9E602'), { prev = false, next = false })
        return
    end

    if step == 2 then
        local items = { ['게집게'] = 1, ['게등껍질'] = 1, ['문어다리'] = 1, ['해마꼬리'] = 1, ['산삼'] = 1 }
        if not me:rmitem(items, ITEM_DELETE_TYPE.GIVE) then
            me:dialog(npc, text('SCRIPT_NPC_156_0B2A470F'), { prev = false, next = false })
            return
        end
        q:step(3)
        me:push_achievement(24, text('SCRIPT_NPC_156_D306E6F4'), 7, 1)
        ::NPC_156_0010::
        local btn = me:dialog(npc, text('SCRIPT_NPC_156_0DE2C386'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_156_0011::
        btn = me:dialog(npc, '.\n\n..\n\n...', { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_156_0010
        end
        ::NPC_156_0012::
        btn = me:dialog(npc, text('SCRIPT_NPC_156_483413B2'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_156_0011
        end
        ::NPC_156_0013::
        btn = me:dialog(npc, text('SCRIPT_NPC_156_CDBEE7E5'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_156_0012
        end
        me:dialog(npc, text('SCRIPT_NPC_156_279CFD17'),
            { prev = false, next = false })
        return
    end

    if step >= 3 then
        me:dialog(npc, '....', { prev = false, next = false })
    end
end

local function run_amber_helmet_craft(me, npc, colors, has_prev)
    local options = {}
    for i = 1, #colors do
        options[i] = colors[i].list_text
    end
    local sel, btn = me:list(npc, text('SCRIPT_NPC_156_F3970D6F'), options, { prev = has_prev })
    if btn == DIALOG_RESULT.QUIT then
        return DIALOG_RESULT.QUIT
    end
    if btn == DIALOG_RESULT.PREV then
        return DIALOG_RESULT.PREV
    end
    if sel == nil or sel < 1 or sel > #colors then
        return DIALOG_RESULT.QUIT
    end
    local color_name = colors[sel].color
    local gem_name = color_name .. '보석'
    local helmet_name = color_name .. '투구'
    local confirm_opt, confirm_btn = me:list(npc, text('SCRIPT_NPC_140_9542EAB7', gem_name), { text('SCRIPT_NPC_156_3E06547D', color_name) },
        { prev = false })
    if confirm_btn == DIALOG_RESULT.QUIT then
        return DIALOG_RESULT.QUIT
    end
    if confirm_opt ~= 1 then
        return DIALOG_RESULT.NEXT
    end
    local code = me:exchange({ ['item'] = { [gem_name] = 1, [ITEM_IRON_DUST] = HELMET_IRON_DUST_COUNT } },
        { ['item'] = { [helmet_name] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        return me:dialog(npc, text('SCRIPT_NPC_156_7D398B04', gem_name, helmet_name),
            { prev = false, next = false })
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        return me:dialog(npc, text('SCRIPT_NPC_156_A9425C0B', helmet_name), { prev = false, next = false })
    end
    return me:dialog(npc, text('SCRIPT_NPC_156_41F225AE', gem_name, helmet_name), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        ::NPC_156_0001::
        local sel, btn = me:pursuit(npc, '안녕하세요. 어떻게 오셨나요?', {
            text('SCRIPT_NPC_156_3C3EE5DE'),
            text('SCRIPT_NPC_156_A8E51F16'),
            text('SCRIPT_NPC_156_2889844F'),
            text('SCRIPT_NPC_156_ADB5A52F'),
            text('SCRIPT_NPC_156_2F2F828E'),
        })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            if run_ice_sword(me, npc) == false then
                return
            end
        elseif sel == 2 then
            run_spirit_summon_shark_weapon(me, npc)
        elseif sel == 3 then
            local r = run_amber_helmet_craft(me, npc, AMBER_HELMET_COLORS, true)
            if r == DIALOG_RESULT.QUIT then
                return
            end
            if r == DIALOG_RESULT.PREV then
                goto NPC_156_0001
            end
        elseif sel == 4 then
            local r = run_amber_helmet_craft(me, npc, LIGHT_AMBER_HELMET_COLORS, true)
            if r == DIALOG_RESULT.QUIT then
                return
            end
            if r == DIALOG_RESULT.PREV then
                goto NPC_156_0001
            end
        elseif sel == 5 then
            local r = run_amber_helmet_craft(me, npc, GOLD_AMBER_HELMET_COLORS, true)
            if r == DIALOG_RESULT.QUIT then
                return
            end
            if r == DIALOG_RESULT.PREV then
                goto NPC_156_0001
            end
        end
        goto NPC_156_0001
    end
}
