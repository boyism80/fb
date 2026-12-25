-- npc: 백의장인
local enum = require('lib.enum')

local DRAGON_AWAKEN_RATES = { 20, 8, 2 }

local DRAGON_WEAPON_LINES = {
    {
        type_name = id2mob(1111):name(),
        options   = { '용마제육검', '용마제칠검', '용마제팔검' },
        success   = { '용마제칠검', '용마제팔검', '용마제구검' },
        failed    = { nil, '[손상]용마제칠검', '[손상]용마제팔검' },
    },
    {
        type_name = id2mob(1112):name(),
        options   = { '용천제육검', '용천제칠검', '용천제팔검' },
        success   = { '용천제칠검', '용천제팔검', '용천제구검' },
        failed    = { nil, '[손상]용천제칠검', '[손상]용천제팔검' },
    },
    {
        type_name = id2mob(1110):name(),
        options   = { '용랑제육봉', '용랑제칠봉', '용랑제팔봉' },
        success   = { '용랑제칠봉', '용랑제팔봉', '용랑제구봉' },
        failed    = { nil, '[손상]용랑제칠봉', '[손상]용랑제팔봉' },
    },
    {
        type_name = id2mob(1109):name(),
        options   = { '용겸제육봉', '용겸제칠봉', '용겸제팔봉' },
        success   = { '용겸제칠봉', '용겸제팔봉', '용겸제구봉' },
        failed    = { nil, '[손상]용겸제칠봉', '[손상]용겸제팔봉' },
    },
}

local AMBER_COLORS = {
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10103):name()), color = '황호박' },
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10100):name()), color = '적호박' },
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10093):name()), color = '녹호박' },
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10101):name()), color = '청호박' },
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10104):name()), color = '회호박' },
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10094):name()), color = '갈호박' },
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10095):name()), color = '자호박' },
}

local LIGHT_AMBER_COLORS = {
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10097):name()), color = '연녹호박' },
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10099):name()), color = '연청호박' },
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10096):name()), color = '연갈호박' },
    { list_text = text('SCRIPT_NPC_140_5D6C268E', id2item(10098):name()), color = '연자호박' },
}

local WEAPON_NAMES = { '별검', '별도', '별봉', '별곤' }

local function show_no_ice_dialog(me, npc)
    me:dialog(npc, text('SCRIPT_NPC_140_51E69D7B'), { prev = false, next = false })
    return true
end

local function run_dragon_weapon_awaken(me, npc)
    ::NPC_140_0001::
    local btn = me:dialog(npc, text('SCRIPT_NPC_140_06CFA931'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_140_0002::
    btn = me:dialog(npc, text('SCRIPT_NPC_140_57CC28BE', id2npc(139):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return false
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_140_0001
    end
    ::NPC_140_0003::
    btn = me:dialog(npc, text('SCRIPT_NPC_140_B28E2149'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return false
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_140_0002
    end
    ::NPC_140_0004::
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_140_1065D624'), { text('SCRIPT_NPC_140_78F61808') }, { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return false
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_140_0003
    end
    if sel ~= 1 then
        return false
    end
    ::NPC_140_0005::
    local type_options = {}
    for _, line in ipairs(DRAGON_WEAPON_LINES) do
        type_options[#type_options + 1] = line.type_name
    end
    local type_sel, type_btn = me:list(npc, text('SCRIPT_NPC_140_5D13635A'), type_options, { prev = true })
    if type_btn == DIALOG_RESULT.QUIT then
        return false
    end
    if type_btn == DIALOG_RESULT.PREV then
        goto NPC_140_0004
    end
    if type_sel < 1 or type_sel > #DRAGON_WEAPON_LINES then
        return false
    end
    local line = DRAGON_WEAPON_LINES[type_sel]
    ::NPC_140_0006::
    local grade_options = {}
    for i, name in ipairs(line.options) do
        grade_options[i] = name2item(name):name()
    end
    local grade_sel, grade_btn = me:list(npc, text('SCRIPT_NPC_140_F6330CB7'), grade_options, { prev = true })
    if grade_btn == DIALOG_RESULT.QUIT then
        return false
    end
    if grade_btn == DIALOG_RESULT.PREV then
        goto NPC_140_0005
    end
    if grade_sel < 1 or grade_sel > 3 then
        return false
    end
    local check_item = line.options[grade_sel]
    local success_item = line.success[grade_sel]
    local failed_item = line.failed[grade_sel]
    local rate = DRAGON_AWAKEN_RATES[grade_sel]
    if not me:has_items({ ['얼음'] = 1, ['은나무가지'] = 1, [check_item] = 1 }) or me:base_hp() < 1000 then
        me:dialog(npc, text('SCRIPT_NPC_140_B4FD09F4'), { prev = false, next = false })
        return true
    end
    local roll = math.random(1, 100)
    local reward_item = (roll <= rate) and success_item or failed_item
    local reward = reward_item and { ['item'] = { [reward_item] = 1 } } or nil
    local code = me:exchange({ ['item'] = { ['얼음'] = 1, ['은나무가지'] = 1, [check_item] = 1 } }, reward)
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_140_B4FD09F4'), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_139_C8BFB727', name2item(reward_item):name()), { prev = false, next = false })
        return true
    end
    me:base_hp(me:base_hp() - 1000, false)
    me:hp(me:maxhp(), false)
    me:update()
    if roll <= rate then
        broadcast(text('SCRIPT_NPC_139_2E78A5A7', me:name(), name2item(check_item):name()), MESSAGE_TYPE.WORLD, BROADCAST_TYPE.WORLD)
        me:dialog(npc, text('SCRIPT_NPC_140_B3EB71DC', name2item(success_item):name()), { prev = false, next = false })
    else
        broadcast(text('SCRIPT_NPC_139_EA802DB4', me:name(), name2item(check_item):name()), MESSAGE_TYPE.WORLD, BROADCAST_TYPE.WORLD)
        me:dialog(npc, text('SCRIPT_NPC_140_20A25D24'), { prev = false, next = false })
    end
    return true
end

local function run_amber_weapon_craft(me, npc, colors)
    local color_opts = {}
    for _, c in ipairs(colors) do
        color_opts[#color_opts + 1] = c.list_text
    end
    local color_sel, color_btn = me:list(npc, text('SCRIPT_NPC_140_7E59EFD9'), color_opts, { prev = true })
    if color_btn == DIALOG_RESULT.PREV then
        return DIALOG_RESULT.PREV
    end
    if color_sel == nil or color_sel < 1 or color_sel > #colors then
        return DIALOG_RESULT.QUIT
    end
    local color_name = colors[color_sel].color
    local weapon_opts = {}
    for _, w in ipairs(WEAPON_NAMES) do
        weapon_opts[#weapon_opts + 1] = name2item(color_name .. w):name()
    end
    local weapon_sel, weapon_btn = me:list(npc, text('SCRIPT_NPC_140_9542EAB7', name2item(color_name .. '별'):name()),
        weapon_opts, { prev = false })
    if weapon_btn == DIALOG_RESULT.PREV then
        return DIALOG_RESULT.PREV
    end
    if weapon_sel == nil or weapon_sel < 1 or weapon_sel > #WEAPON_NAMES then
        return DIALOG_RESULT.QUIT
    end
    local star_item = color_name .. '별'
    local result_name = color_name .. WEAPON_NAMES[weapon_sel]
    local code = me:exchange({ ['item'] = { [star_item] = 1, ['죽은지네'] = 1 } },
        { ['item'] = { [result_name] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_140_0202253E', name2item(star_item):name(), id2item(10162):name()), { prev = false, next = false })
        return DIALOG_RESULT.NEXT
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_140_D1E90125', name2item(result_name):name()), { prev = false, next = false })
        return DIALOG_RESULT.NEXT
    end
    me:dialog(npc, text('SCRIPT_NPC_140_A9E80003', name2item(star_item):name(), name2item(result_name):name()),
        { prev = false, next = false })
    return DIALOG_RESULT.NEXT
end

return {
    on_click = function(me, npc)
        if not me:has_items('얼음', 1) then
            show_no_ice_dialog(me, npc)
            return
        end
        ::NPC_140_START::
        local main_opt = me:list(npc, text('SCRIPT_NPC_140_E34CFBFE'), {
            text('SCRIPT_NPC_140_709BA19F'),
            text('SCRIPT_NPC_140_C091CC32'),
            text('SCRIPT_NPC_140_4276584D'),
        }, { prev = false })
        if main_opt == nil then
            return
        end
        if main_opt == 1 then
            if run_dragon_weapon_awaken(me, npc) == false then
                return
            end
        elseif main_opt == 2 then
            local r = run_amber_weapon_craft(me, npc, AMBER_COLORS)
            if r == DIALOG_RESULT.QUIT then
                return
            end
            if r == DIALOG_RESULT.PREV then
                goto NPC_140_START
            end
        elseif main_opt == 3 then
            local r = run_amber_weapon_craft(me, npc, LIGHT_AMBER_COLORS)
            if r == DIALOG_RESULT.QUIT then
                return
            end
            if r == DIALOG_RESULT.PREV then
                goto NPC_140_START
            end
        end
    end
}
