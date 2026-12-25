-- npc: 한빙장
local quest = require('lib.quest')
local enum = require('lib.enum')

local ITEM_ICE = '얼음'
local ITEM_ICE_SWORD = '얼음칼'
local ICE_SWORD_COST = 100
local ICE_SWORD_SUCCESS_CHANCE = 8

local AMBER_HELMET_COLORS = {
    { list_text = text('SCRIPT_NPC_156_5D6C268E', id2item(10091):name()), color = '황호박' },
    { list_text = text('SCRIPT_NPC_156_5D6C268E', id2item(10088):name()), color = '적호박' },
    { list_text = text('SCRIPT_NPC_156_5D6C268E', id2item(10081):name()), color = '녹호박' },
    { list_text = text('SCRIPT_NPC_156_5D6C268E', id2item(10089):name()), color = '청호박' },
    { list_text = text('SCRIPT_NPC_156_5D6C268E', id2item(10092):name()), color = '회호박' },
    { list_text = text('SCRIPT_NPC_156_5D6C268E', id2item(10082):name()), color = '갈호박' },
    { list_text = text('SCRIPT_NPC_156_5D6C268E', id2item(10083):name()), color = '자호박' },
}

local LIGHT_AMBER_HELMET_COLORS = {
    { list_text = text('SCRIPT_NPC_156_CBF424A9', id2item(10085):name()), color = '연녹호박' },
    { list_text = text('SCRIPT_NPC_156_CBF424A9', id2item(10087):name()), color = '연청호박' },
    { list_text = text('SCRIPT_NPC_156_CBF424A9', id2item(10084):name()), color = '연갈호박' },
    { list_text = text('SCRIPT_NPC_156_CBF424A9', id2item(10086):name()), color = '연자호박' },
}

local GOLD_AMBER_HELMET_COLORS = {
    { list_text = text('SCRIPT_NPC_156_5D6C268E', id2item(10090):name()), color = '황금호박' },
}

local ITEM_IRON_DUST = '쇠가루'
local HELMET_IRON_DUST_COUNT = 2

local function run_ice_sword(me, npc)
    ::NPC_156_0002::
    local sel, btn = me:list(npc, text('SCRIPT_NPC_156_B99BD819'), {
        text('SCRIPT_NPC_156_B8DC274C', id2item(29):name()),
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
        me:dialog(npc, text('SCRIPT_NPC_156_4658108E', id2item(29):name()),
            { prev = false, next = false })
        return true
    end
    if sel == 2 then
        if not me:has_items(ITEM_ICE, ICE_SWORD_COST) then
            me:dialog(npc, text('SCRIPT_NPC_156_68B5481F', id2item(29):name()), { prev = false, next = false })
            return true
        end
        btn = me:dialog(npc,
            text('SCRIPT_NPC_156_314D2808', id2item(29):name()),
            { prev = false, next = true })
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
            me:dialog(npc, text('SCRIPT_NPC_156_68B5481F', id2item(29):name()), { prev = false, next = false })
            return true
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_156_D1E90125', id2item(29):name()), { prev = false, next = false })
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
    local shark_general_name = id2mob(1092):name()
    if step == 1 then
        local sel = me:list(npc, ' ', { text('SCRIPT_NPC_156_1BA394E7', shark_general_name) }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        sel = me:list(npc, text('SCRIPT_NPC_156_39B477E6'), { '...' }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        sel = me:list(npc, text('SCRIPT_NPC_156_FEAD47E4', shark_general_name), { text('SCRIPT_NPC_156_AF8FA0F3') }, { prev = false })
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
        me:push_achievement(24, text('SCRIPT_NPC_156_5DF4753C', id2npc(156):name()), 7, 1)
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
        me:push_achievement(24, text('SCRIPT_NPC_156_1A4EC9BD', id2npc(156):name()), 7, 1)
        ::NPC_156_0010::
        local btn = me:dialog(npc, text('SCRIPT_NPC_156_0DE2C386'), { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_156_0011::
        btn = me:dialog(npc, '.\n\n..\n\n...', { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_156_0010
        end
        ::NPC_156_0012::
        btn = me:dialog(npc, text('SCRIPT_NPC_156_483413B2'), { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_156_0011
        end
        ::NPC_156_0013::
        btn = me:dialog(npc, text('SCRIPT_NPC_156_AED31D9B', shark_general_name, shark_general_name), { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_156_0012
        end
        me:dialog(npc, text('SCRIPT_NPC_156_279CFD17'),
            { prev = false, next = false, wide = true })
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
    local confirm_opt, confirm_btn = me:list(npc, text('SCRIPT_NPC_140_9542EAB7', name2item(gem_name):name()), { text('SCRIPT_NPC_156_3E06547D', name2item(color_name):name()) },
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
        return me:dialog(npc, text('SCRIPT_NPC_156_D17371DA', name2item(gem_name):name(), name2item(helmet_name):name(), id2item(20001):name()),
            { prev = false, next = false })
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        return me:dialog(npc, text('SCRIPT_NPC_156_A9425C0B', name2item(helmet_name):name()), { prev = false, next = false })
    end
    return me:dialog(npc, text('SCRIPT_NPC_156_41F225AE', name2item(gem_name):name(), name2item(helmet_name):name()), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        ::NPC_156_0001::
        local sel, btn = me:pursuit(npc, text('SCRIPT_NPC_156_4F604C01'), {
            text('SCRIPT_NPC_156_64215976', id2item(29):name()),
            text('SCRIPT_NPC_156_A8E51F16'),
            text('SCRIPT_NPC_156_2889844F'),
            text('SCRIPT_NPC_156_ADB5A52F'),
            text('SCRIPT_NPC_156_64215976', id2item(1330):name()),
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
