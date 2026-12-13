-- npc: 도호귀인
local HP_MIN_LEVEL = 90

local HP_PROMOTION_CAP = {
    warrior = { 80000, 250000, 1600000, 1600000 },
    mage    = { 35000, 170000, 1000000, 1000000 },
}

local HP_CLASS_PROFILE = {
    [CLASS.WARRIOR] = 'warrior',
    [CLASS.ROGUE]   = 'warrior',
    [CLASS.MAGE]    = 'mage',
    [CLASS.POET]    = 'mage',
}

local HP_TIERS = {
    warrior = {
        { min_hp = 0, exp = 10000000, hp = 50 },
        { min_hp = 800000, exp = 20000000, hp = 50 },
        { min_hp = 1000000, exp = 50000000, hp = 50 },
        { min_hp = 1200000, exp = 100000000, hp = 50 },
        { min_hp = 1500000, exp = 200000000, hp = 50 },
        { min_hp = 1700000, exp = 300000000, hp = 50 },
        { min_hp = 2000000, exp = 400000000, hp = 50 },
        { min_hp = 2200000, exp = 600000000, hp = 50 },
        { min_hp = 2500000, exp = 900000000, hp = 50 },
        { min_hp = 3000000, exp = 2000000000, hp = 50 },
        { min_hp = 3100000, exp = 2000000000, hp = 25 },
        { min_hp = 3200000, exp = 2000000000, hp = 10 },
        { min_hp = 3300000, exp = 2000000000, hp = 5 },
        { min_hp = 3400000, exp = 2000000000, hp = 3 },
        { min_hp = 3500000, exp = 2000000000, hp = 1 },
    },
    mage = {
        { min_hp = 0, exp = 10000000, hp = 50 },
        { min_hp = 400000, exp = 20000000, hp = 50 },
        { min_hp = 500000, exp = 50000000, hp = 50 },
        { min_hp = 600000, exp = 100000000, hp = 50 },
        { min_hp = 700000, exp = 200000000, hp = 50 },
        { min_hp = 800000, exp = 300000000, hp = 50 },
        { min_hp = 900000, exp = 400000000, hp = 50 },
        { min_hp = 1000000, exp = 600000000, hp = 50 },
        { min_hp = 1100000, exp = 900000000, hp = 50 },
        { min_hp = 1200000, exp = 1200000000, hp = 50 },
        { min_hp = 1250000, exp = 2000000000, hp = 50 },
        { min_hp = 1300000, exp = 2000000000, hp = 25 },
        { min_hp = 1400000, exp = 2000000000, hp = 10 },
        { min_hp = 1500000, exp = 2000000000, hp = 5 },
    },
}

local MP_PROMOTION_CAP = {
    warrior = nil,
    mage    = { 30000, 110000, 1000000, 1000000 },
}

local MP_TIERS = {
    warrior = {
        { min_mp = 0, exp = 10000000, mp = 25 },
        { min_mp = 100000, exp = 40000000, mp = 25 },
        { min_mp = 150000, exp = 50000000, mp = 25 },
        { min_mp = 200000, exp = 100000000, mp = 25 },
        { min_mp = 250000, exp = 200000000, mp = 25 },
        { min_mp = 300000, exp = 200000000, mp = 25 },
        { min_mp = 400000, exp = 400000000, mp = 25 },
        { min_mp = 450000, exp = 600000000, mp = 25 },
        { min_mp = 500000, exp = 1000000000, mp = 25 },
        { min_mp = 550000, exp = 2000000000, mp = 25 },
        { min_mp = 600000, exp = 2000000000, mp = 15 },
        { min_mp = 650000, exp = 2000000000, mp = 10 },
        { min_mp = 700000, exp = 2000000000, mp = 5 },
    },
    mage = {
        { min_mp = 0, exp = 10000000, mp = 25 },
        { min_mp = 600000, exp = 20000000, mp = 25 },
        { min_mp = 700000, exp = 50000000, mp = 25 },
        { min_mp = 800000, exp = 100000000, mp = 25 },
        { min_mp = 900000, exp = 200000000, mp = 25 },
        { min_mp = 1000000, exp = 300000000, mp = 25 },
        { min_mp = 1100000, exp = 400000000, mp = 25 },
        { min_mp = 1200000, exp = 600000000, mp = 25 },
        { min_mp = 1400000, exp = 900000000, mp = 25 },
        { min_mp = 1550000, exp = 2000000000, mp = 25 },
        { min_mp = 1600000, exp = 2000000000, mp = 15 },
        { min_mp = 1650000, exp = 2000000000, mp = 10 },
        { min_mp = 1700000, exp = 2000000000, mp = 5 },
        { min_mp = 1750000, exp = 2000000000, mp = 3 },
        { min_mp = 1800000, exp = 2000000000, mp = 1 },
    },
}

local function hp_tier_for(profile, base_hp)
    local tiers = HP_TIERS[profile]
    for i = #tiers, 1, -1 do
        if base_hp >= tiers[i].min_hp then
            return tiers[i]
        end
    end
    return tiers[1]
end

local function mp_tier_for(profile, base_mp)
    local tiers = MP_TIERS[profile]
    for i = #tiers, 1, -1 do
        if base_mp >= tiers[i].min_mp then
            return tiers[i]
        end
    end
    return tiers[1]
end

local STAT_MIN_LEVEL = 99
local STAT_EXP_COST = 10000000
local STAT_CAP = 130

local function run_buy_stat(me, npc, stat_key, stat_name)
    if me:level() < STAT_MIN_LEVEL then
        if me:dialog(npc, text('SCRIPT_NPC_28_ADADF536'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
            return false
        end
        return true
    end
    local getter = ({ str = me.base_str, dex = me.base_dex, int = me.base_int })[stat_key]
    local setter = ({ str = me.base_str, dex = me.base_dex, int = me.base_int })[stat_key]
    local current = getter(me)
    if current >= STAT_CAP then
        if me:dialog(npc, text('SCRIPT_NPC_28_3B1A137F'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
            return false
        end
        return true
    end
    if not me:consume({ ['exp'] = STAT_EXP_COST }) then
        if me:dialog(npc, text('SCRIPT_NPC_28_F7AD3614'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
            return false
        end
        return true
    end
    setter(me, current + 1)
    if me:dialog(npc, text('SCRIPT_NPC_28_78101B9C', stat_name), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
        return false
    end
    return true
end

local function run_init_dialogs(me, npc)
    local button
    ::NPC_28_0001::
    button = me:dialog(npc, text('SCRIPT_NPC_28_B75141DC'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_28_0002::
    button = me:dialog(npc, text('SCRIPT_NPC_28_3BC43674'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0001
    end
    ::NPC_28_0003::
    button = me:dialog(npc, text('SCRIPT_NPC_28_6ADF4E47'),
        { prev = true, next = false })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0002
    end
    return true
end

local function run_buy_hp(me, npc)
    local button

    ::NPC_28_0010::
    button = me:dialog(npc, text('SCRIPT_NPC_28_F90FF88F'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_28_0011::
    button = me:dialog(npc, text('SCRIPT_NPC_28_44E0154D'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0010
    end

    ::NPC_28_0012::
    button = me:dialog(npc, text('SCRIPT_NPC_28_F132EFDB'),
        { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0011
    end

    if me:level() < HP_MIN_LEVEL then
        me:dialog(npc, text('SCRIPT_NPC_28_7000D82E'), { prev = false, next = false })
        return true
    end

    ::NPC_28_0013::
    button = me:dialog(npc, text('SCRIPT_NPC_28_5440D53E'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0012
    end

    local profile = HP_CLASS_PROFILE[me:class()] or 'warrior'
    local promotion = me:promotion()
    local base_hp = me:base_hp()
    local caps = HP_PROMOTION_CAP[profile]
    if caps and caps[promotion] and base_hp >= caps[promotion] then
        if promotion >= 4 then
            me:dialog(npc, text('SCRIPT_NPC_28_EFDBB976'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_28_FC7CCB85'), { prev = false, next = false })
        end
        return true
    end

    local tier = hp_tier_for(profile, base_hp)
    local step = me:input(npc, text('SCRIPT_NPC_28_C81298AA', tier.hp),
        { top = text('SCRIPT_NPC_28_E38583A0'), bottom = text('SCRIPT_NPC_28_038F0BF0') })
    if type(step) ~= 'string' then
        return false
    end
    local step_num = math.tointeger(tonumber(step))
    if step_num == nil or step_num <= 0 then
        me:dialog(npc, text('SCRIPT_NPC_28_BB99F0DE'), { prev = false, next = false })
        return true
    end
    if step_num > me:exp() // tier.exp then
        me:dialog(npc, text('SCRIPT_NPC_28_B17133EF'), { prev = false, next = false })
        return true
    end
    if not me:consume({ ['exp'] = step_num * tier.exp }) then
        me:dialog(npc, text('SCRIPT_NPC_28_B17133EF'), { prev = false, next = false })
        return true
    end

    me:base_hp(me:base_hp() + (step_num * tier.hp))

    button = me:dialog(npc, text('SCRIPT_NPC_28_59B7E1F7', step_num),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    button = me:dialog(npc, text('SCRIPT_NPC_28_22914E1A', me:maxhp()),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    button = me:dialog(npc, text('SCRIPT_NPC_28_80CC96DF'), { prev = false, next = false })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    return true
end

local function run_buy_mp(me, npc)
    local button

    ::NPC_28_0020::
    button = me:dialog(npc, text('SCRIPT_NPC_28_422A50CC'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_28_0021::
    button = me:dialog(npc, text('SCRIPT_NPC_28_D6CF8F00'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0020
    end

    ::NPC_28_0022::
    button = me:dialog(npc, text('SCRIPT_NPC_28_288F04E4'),
        { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0021
    end

    if me:level() < HP_MIN_LEVEL then
        me:dialog(npc, text('SCRIPT_NPC_28_7000D82E'), { prev = false, next = false })
        return true
    end

    ::NPC_28_0023::
    button = me:dialog(npc, text('SCRIPT_NPC_28_5440D53E'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0022
    end

    local profile = HP_CLASS_PROFILE[me:class()] or 'warrior'
    local promotion = me:promotion()
    local base_mp = me:base_mp()
    local caps = MP_PROMOTION_CAP[profile]
    if caps and caps[promotion] and base_mp >= caps[promotion] then
        me:dialog(npc, text('SCRIPT_NPC_28_EFDBB976'), { prev = false, next = false })
        return true
    end

    local tier = mp_tier_for(profile, base_mp)
    local step = me:input(npc, text('SCRIPT_NPC_28_850FF549', tier.mp),
        { top = text('SCRIPT_NPC_28_E38583A0'), bottom = text('SCRIPT_NPC_28_038F0BF0') })
    if type(step) ~= 'string' then
        return false
    end
    local step_num = math.tointeger(tonumber(step))
    if step_num == nil or step_num <= 0 then
        me:dialog(npc, text('SCRIPT_NPC_28_BB99F0DE'), { prev = false, next = false })
        return true
    end
    if step_num > me:exp() // tier.exp then
        me:dialog(npc, text('SCRIPT_NPC_28_B17133EF'), { prev = false, next = false })
        return true
    end
    if not me:consume({ ['exp'] = step_num * tier.exp }) then
        me:dialog(npc, text('SCRIPT_NPC_28_B17133EF'), { prev = false, next = false })
        return true
    end

    me:base_mp(me:base_mp() + (step_num * tier.mp))

    button = me:dialog(npc, text('SCRIPT_NPC_28_18DBDCA5', step_num),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    button = me:dialog(npc, text('SCRIPT_NPC_28_8C78C20D', me:maxmp()),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    button = me:dialog(npc, text('SCRIPT_NPC_28_15092624'), { prev = false, next = false })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    return true
end

local function run_change_face(me, npc)
    local index, button = me:list(npc, text('SCRIPT_NPC_28_D1EEDD3C'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
    if index ~= 1 then
        return false
    end
    index, button = me:list(npc, text('SCRIPT_NPC_28_A2FDAE18'), { text('SCRIPT_NPC_28_56EC8857'), text('SCRIPT_NPC_28_2B9D8C2F') })
    if index ~= 1 then
        return false
    end
    index, button = me:list(npc, text('SCRIPT_NPC_28_FAC5AEA4'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
    if index ~= 1 then
        return false
    end

    ::NPC_28_0030::
    button = me:dialog(npc, text('SCRIPT_NPC_28_DAC11F98'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_28_0031::
    button = me:dialog(npc,
        text('SCRIPT_NPC_28_4B9969EF'),
        { prev = true, next = false })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0030
    end

    local hair = 0
    while true do
        local portrait = {
            ['hair'] = hair,
            ['hair_color'] = me:color(),
            ['gender'] = me:gender()
        }
        local equipments = me:equipments()
        if equipments[EQUIPMENT_PARTS.ARMOR] ~= nil then
            local model = equipments[EQUIPMENT_PARTS.ARMOR]:model()
            portrait['armor'] = model:dress()
            portrait['armor_color'] = me:armor_color()
        end
        if equipments[EQUIPMENT_PARTS.WEAPON] ~= nil then
            local model = equipments[EQUIPMENT_PARTS.WEAPON]:model()
            portrait['weapon'] = model:dress()
        end
        if equipments[EQUIPMENT_PARTS.SHIELD] ~= nil then
            local model = equipments[EQUIPMENT_PARTS.SHIELD]:model()
            portrait['shield'] = model:dress()
        end
        index, button = me:list(portrait, text('SCRIPT_NPC_28_A6551123'),
            { text('SCRIPT_NPC_28_08109E41'), text('SCRIPT_NPC_28_C1898CE9'), text('SCRIPT_NPC_28_75C2B442'), text('SCRIPT_NPC_28_F69FC27A') }, { prev = false })
        if index == nil then
            return false
        end

        if index == 1 then
            if me:dialog(npc, text('SCRIPT_NPC_28_1F896F5B'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return false
            end
            if me:consume({ money = 1000000 }) ~= true then
                if me:dialog(npc, text('SCRIPT_NPC_28_8D7773D0'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                    return false
                end
                return true
            end
            me:hair(hair)
            if me:dialog(npc, text('SCRIPT_NPC_28_BD000FF2'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return false
            end
            if me:dialog(npc, text('SCRIPT_NPC_28_44DD586D'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return false
            end
            return true
        elseif index == 2 then
            hair = (hair - 1 + 102) % 102
        elseif index == 3 then
            hair = (hair + 1) % 102
        elseif index == 4 then
            me:dialog(npc, text('SCRIPT_NPC_28_F69FC27A'))
            return false
        end
    end
end

local function run_change_gender(me, npc)
    local button
    ::NPC_28_0040::
    button = me:dialog(npc, text('SCRIPT_NPC_28_C9770D80'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_28_0041::
    button = me:dialog(npc, text('SCRIPT_NPC_28_58E0719B'),
        { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_28_0040
    end

    local index, list_btn = me:list(npc,
        text('SCRIPT_NPC_28_67815AA8'),
        { text('SCRIPT_NPC_28_A842629A'), text('SCRIPT_NPC_28_605565D9') })
    if list_btn == DIALOG_RESULT.QUIT then
        return false
    end
    if index ~= 1 then
        return false
    end

    button = me:dialog(npc, text('SCRIPT_NPC_28_52E16715'),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    local equipments = me:equipments()
    local naked = true
    for _parts, _equipment in pairs(equipments) do
        naked = false
        break
    end
    if not naked then
        me:dialog(npc, text('SCRIPT_NPC_28_E59663E6'))
        return false
    end

    button = me:dialog(npc, text('SCRIPT_NPC_28_186811EF'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    local money = me:money()
    local price = 100000
    if price > money then
        me:dialog(npc, text('SCRIPT_NPC_28_66D0116A'))
        return false
    end

    button = me:dialog(npc, text('SCRIPT_NPC_28_CC8308C4'),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    button = me:dialog(npc, text('SCRIPT_NPC_28_C0ECFE44'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end

    local m = me:marriage()
    if m.married then
        me:dialog(npc, text('SCRIPT_NPC_28_E7EA07A6'))
        return false
    end

    button = me:dialog(npc, text('SCRIPT_NPC_28_6FF8C597'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end

    local gender = me:gender()
    local gender_from, gender_to
    if gender == GENDER.MALE then
        gender_from = text('SCRIPT_NPC_28_A29C7FB4')
        gender_to = text('SCRIPT_NPC_28_E75D4BA8')
    else
        gender_from = text('SCRIPT_NPC_28_E75D4BA8')
        gender_to = text('SCRIPT_NPC_28_A29C7FB4')
    end
    index, list_btn = me:list(npc, text('SCRIPT_NPC_28_582691B4', gender_to), { text('MESSAGE_YES'), text('MESSAGE_NO') })
    if list_btn == DIALOG_RESULT.QUIT then
        return false
    end
    if index ~= 1 then
        return false
    end

    button = me:dialog(npc, text('SCRIPT_NPC_28_5C07381A'),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end

    if not me:consume({ ['money'] = price }) then
        me:dialog(npc, text('SCRIPT_NPC_28_66D0116A'))
        return false
    end
    if gender == GENDER.MALE then
        me:gender(GENDER.FEMALE)
    else
        me:gender(GENDER.MALE)
    end
    button = me:dialog(npc,
        text('SCRIPT_NPC_28_50F56ACA', gender_to, gender_from, gender_to), { prev = false, next = false })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    return true
end

return {
    on_click = function(me, npc)
        while true do
            if not run_init_dialogs(me, npc) then
                return
            end
            local index, button = me:pursuit(npc, text('SCRIPT_NPC_28_50705BD0'), {
                text('SCRIPT_NPC_28_11B100EB'), text('SCRIPT_NPC_28_0582137E'), text('SCRIPT_NPC_28_D35F13AB'), text('SCRIPT_NPC_28_F6884288'), text('SCRIPT_NPC_28_EAA1AF4D'), text(
                'SCRIPT_NPC_28_30AD1572'), text('SCRIPT_NPC_28_99C28B8B'),
            })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if index == 1 then
                if not run_buy_stat(me, npc, 'str', text('SCRIPT_NPC_28_EF089EF7')) then
                    return
                end
            elseif index == 2 then
                if not run_buy_stat(me, npc, 'int', text('SCRIPT_NPC_28_B08EB696')) then
                    return
                end
            elseif index == 3 then
                if not run_buy_stat(me, npc, 'dex', text('SCRIPT_NPC_28_983FFCFE')) then
                    return
                end
            elseif index == 4 then
                if not run_buy_hp(me, npc) then
                    return
                end
            elseif index == 5 then
                if not run_buy_mp(me, npc) then
                    return
                end
            elseif index == 6 then
                if not run_change_face(me, npc) then
                    return
                end
            elseif index == 7 then
                if not run_change_gender(me, npc) then
                    return
                end
            else
                return
            end
        end
    end
}
