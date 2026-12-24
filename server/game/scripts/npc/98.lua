-- npc: 용노인

local REQUIRED_FANGS = {
    '진룡의어금니',
    '묵룡의어금니',
    '흑룡의어금니',
    '감룡의어금니'
}

local DESTINATIONS = {
    {
        option = text('SCRIPT_NPC_98_A41A00C9', id2mob(1115):name()),
        map = 666,
        mob = 1115,
        confirm = text('SCRIPT_NPC_98_7CD787F4', id2mob(1115):name())
    },
    {
        option = text('SCRIPT_NPC_98_22F4E174', id2mob(1116):name()),
        map = 667,
        mob = 1116,
        confirm = text('SCRIPT_NPC_98_5E5F4AD6', id2mob(1116):name())
    },
    {
        option = text('SCRIPT_NPC_98_22F4E174', id2mob(1114):name()),
        map = 668,
        mob = 1114,
        confirm = text('SCRIPT_NPC_98_5E5F4AD6', id2mob(1114):name())
    },
    {
        option = text('SCRIPT_NPC_98_22F4E174', id2mob(1113):name()),
        map = 669,
        mob = 1113,
        confirm = text('SCRIPT_NPC_98_5E5F4AD6', id2mob(1113):name())
    }
}

local INVENTORY_CAPACITY = 52

local function find_nearby_character(me, name)
    for _, ch in pairs(me:nears(OBJECT_TYPE.CHARACTER)) do
        if ch:name() == name then
            return ch
        end
    end

    return nil
end

local function has_empty_slot(ch)
    local count = 0
    for _ in pairs(ch:items()) do
        count = count + 1
    end
    return count < INVENTORY_CAPACITY
end

local function hello(me, npc)
    local dest_options = {}
    for i, dest in ipairs(DESTINATIONS) do
        dest_options[i] = dest.option
    end

    ::NPC_98_0001::
    local selected, button = me:pursuit(npc, text('SCRIPT_NPC_98_16FDE6F2'), { text('SCRIPT_NPC_98_9C0F8E5E'), text('SCRIPT_NPC_98_5816608D') })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if selected ~= 1 then
        return
    end

    ::NPC_98_0002::
    button = me:dialog(npc, text('SCRIPT_NPC_98_C2FC9FA2'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    ::NPC_98_0003::
    button = me:dialog(npc, text('SCRIPT_NPC_98_08A92B7E'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0002
    end

    ::NPC_98_0004::
    button = me:dialog(npc, text('SCRIPT_NPC_98_77B27EC8'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0003
    end

    selected, button = me:list(npc, text('SCRIPT_NPC_98_FE739F1F'), { text('SCRIPT_NPC_98_F3DDCEE1'), text('SCRIPT_NPC_98_5FB20166') })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if selected ~= 1 then
        return
    end

    ::NPC_98_0006::
    button = me:dialog(npc, text('SCRIPT_NPC_98_1AFA5EFD'), { prev = false, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    ::NPC_98_0007::
    button = me:dialog(npc, text('SCRIPT_NPC_98_2E53DAEC'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0006
    end

    ::NPC_98_0008::
    button = me:dialog(npc, text('SCRIPT_NPC_98_4BDDAF34'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0007
    end

    ::NPC_98_0009::
    button = me:dialog(npc, text('SCRIPT_NPC_98_E507CE19'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0008
    end

    ::NPC_98_0010::
    button = me:dialog(npc, text('SCRIPT_NPC_98_E38C14E5'),
        { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0009
    end

    ::NPC_98_0011::
    button = me:dialog(npc, text('SCRIPT_NPC_98_F2C6894D'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0010
    end

    ::NPC_98_0012::
    button = me:dialog(npc, text('SCRIPT_NPC_98_7BF87978'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0011
    end

    ::NPC_98_0013::
    button = me:dialog(npc, text('SCRIPT_NPC_98_0FFD90CA'),
        { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0012
    end

    ::NPC_98_0014::
    button = me:dialog(npc, text('SCRIPT_NPC_98_AB01BEAA'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0013
    end

    ::NPC_98_0015::
    button = me:dialog(npc, text('SCRIPT_NPC_98_B27AA99C'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0014
    end

    ::NPC_98_0016::
    button = me:dialog(npc, text('SCRIPT_NPC_98_EAF9993A'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0015
    end

    ::NPC_98_0017::
    button = me:dialog(npc, text('SCRIPT_NPC_98_F8ACD529'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0016
    end

    ::NPC_98_0018::
    button = me:dialog(npc, text('SCRIPT_NPC_98_FBAAF14D'), { prev = true, next = true, wide = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0017
    end

    if not me:has_items({
            ['진룡의어금니'] = 1,
            ['묵룡의어금니'] = 1,
            ['흑룡의어금니'] = 1,
            ['감룡의어금니'] = 1
        }) then
        me:dialog(npc, text('SCRIPT_NPC_98_29DB2352'), { prev = false, next = false, wide = true })
        return
    end

    ::NPC_98_0019::
    button = me:dialog(npc, text('SCRIPT_NPC_98_A4F4C3F0'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    ::NPC_98_0020::
    button = me:dialog(npc, text('SCRIPT_NPC_98_75B46283'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0019
    end

    ::NPC_98_0021::
    button = me:dialog(npc, text('SCRIPT_NPC_98_8FE29D4C', id2mob(1115):name()), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0020
    end

    ::NPC_98_0022::
    button = me:dialog(npc, text('SCRIPT_NPC_98_CDE02217', id2mob(1116):name()), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0021
    end

    ::NPC_98_0023::
    button = me:dialog(npc, text('SCRIPT_NPC_98_DBD13047', id2mob(1114):name()), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0022
    end

    ::NPC_98_0024::
    button = me:dialog(npc, text('SCRIPT_NPC_98_A0567FBE', id2mob(1113):name()), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_98_0023
    end

    selected, button = me:list(npc, text('SCRIPT_NPC_98_DAF29444'), dest_options)
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if selected == nil or selected < 1 or selected > #DESTINATIONS then
        return
    end

    local dest = DESTINATIONS[selected]
    local map = id2map(dest.map)
    if map == nil then
        me:dialog(npc, text('MESSAGE_ASSET_INVALID_MAP_NAME'), { prev = false, next = false })
        return
    end

    button = me:dialog(npc, dest.confirm, { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    selected, button = me:list(npc, text('SCRIPT_NPC_98_CB719287'), { text('SCRIPT_NPC_98_579AC6E4'), text('SCRIPT_NPC_98_3EDBAF02') })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    local friend = nil
    if selected == 1 then
        ::NPC_98_0029::
        local friend_name = me:input(npc, text('SCRIPT_NPC_98_8C3A4D5A'),
            { top = text('SCRIPT_NPC_98_043D089E'), bottom = text('SCRIPT_LIB_NPC_D6951045'), maxlen = 12, prev = false })
        if friend_name == DIALOG_RESULT.QUIT or type(friend_name) ~= 'string' or friend_name == '' then
            return
        end
        if friend_name == me:name() then
            button = me:dialog(npc, text('SCRIPT_NPC_98_23532099'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_98_0029
        end

        local found = find_nearby_character(me, friend_name)
        if found == nil then
            button = me:dialog(npc, text('SCRIPT_NPC_98_57EB2DA0', friend_name), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_98_0029
        end

        friend = found

        button = me:dialog(npc, text('SCRIPT_NPC_98_479F7614'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if not has_empty_slot(friend) then
            me:dialog(npc, text('SCRIPT_NPC_98_697136A1'), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_222_82BE116B', friend:name()), { immediate = true })
        local agreed = friend:menu(npc, text('SCRIPT_NPC_98_33327C52', me:name()), { text('MESSAGE_YES'), text('MESSAGE_NO') })
        if agreed ~= 1 then
            me:dialog(npc, text('SCRIPT_NPC_222_02DED077', friend:name()), { prev = false, next = false })
            return
        end
    end

    button = me:dialog(npc, text('SCRIPT_NPC_98_7CC86078'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    if not me:has_items({
            ['진룡의어금니'] = 1,
            ['묵룡의어금니'] = 1,
            ['흑룡의어금니'] = 1,
            ['감룡의어금니'] = 1
        }) then
        me:dialog(npc, text('SCRIPT_NPC_98_29DB2352'), { prev = false, next = false })
        return
    end

    if friend ~= nil and find_nearby_character(me, friend:name()) == nil then
        me:dialog(npc, text('SCRIPT_NPC_98_30783A6D'), { prev = false, next = false })
        return
    end

    local inst = map:clone()
    if inst == nil then
        me:dialog(npc, text('SCRIPT_NPC_98_ABC5985A'), { prev = false, next = false })
        return
    end

    local dirs = { DIRECTION.TOP, DIRECTION.RIGHT, DIRECTION.BOTTOM, DIRECTION.LEFT }
    if inst:spawn_mob(dest.mob, 10, 10, { direction = dirs[math.random(1, 4)] }) == nil then
        inst:destroy()
        me:dialog(npc, text('SCRIPT_NPC_98_ABC5985A'), { prev = false, next = false })
        return
    end

    local entered = me:map(inst, { math.random(11, 14), math.random(22, 24) }, {
        before = {
            script = 'scripts/npc/98.lua',
            func = 'on_before_warp',
        },
    })
    if entered ~= true then
        inst:destroy()
    elseif friend ~= nil then
        friend:map(inst, { math.random(11, 14), math.random(22, 24) })
    end
end

return {
    on_click = function(me, npc)
    end,

    on_hello = function(me, npc)
        hello(me, npc)
        return true
    end,

    on_before_warp = function(me)
        local fangs = {}
        for _, name in ipairs(REQUIRED_FANGS) do
            fangs[name] = 1
        end
        return me:rmitem(fangs, ITEM_DELETE_TYPE.GIVE) == true
    end,
}
