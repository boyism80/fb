-- npc: 백룡장
local function run_pardon_placeholder(me, npc)
    me:dialog(npc, text('SCRIPT_NPC_274_B06664F0'), { prev = false, next = false })
end

local function run_nation_change(me, npc)
    local nation = me:nation()
    local target_name, target_nation, cost
    if nation == NATION.GOGURYEO then
        target_name = text('SCRIPT_NPC_274_D71A8794')
        target_nation = NATION.BUYEO
        cost = 300000
    elseif nation == NATION.BUYEO then
        target_name = text('SCRIPT_NPC_274_0EE1F40A')
        target_nation = NATION.GOGURYEO
        cost = 30000
    else
        me:dialog(npc, text('SCRIPT_NPC_274_D30B8525'), { prev = false, next = false })
        return true
    end
    local cost_msg = (cost == 300000) and text('SCRIPT_NPC_274_7153DBD0') or text('SCRIPT_NPC_274_C8AA6708')
    ::NPC_274_0001::
    local btn = me:dialog(npc, text('SCRIPT_NPC_274_A8E13B5D'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    ::NPC_274_0002::
    local sel4, lb4 = me:list(npc, text('SCRIPT_NPC_274_30B3DFE5', cost_msg, target_name), {
        text('SCRIPT_NPC_274_503858BE', target_name),
        text('SCRIPT_NPC_274_3CDFF28F'),
    }, { prev = true })
    if lb4 == DIALOG_RESULT.QUIT then
        return true
    end
    if lb4 == DIALOG_RESULT.PREV then
        goto NPC_274_0001
    end
    if sel4 ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_274_D30B8525'), { prev = false, next = false })
        return true
    end
    if me:consume({ money = cost }) ~= true then
        me:dialog(npc, text('SCRIPT_NPC_274_D3AD537A'), { prev = false, next = false })
        return true
    end
    me:nation(target_nation)
    btn = me:dialog(npc, text('SCRIPT_NPC_274_254DCEF2'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    me:dialog(npc, text('SCRIPT_NPC_274_31EA29C1', target_name), { prev = false, next = false })
    return true
end

local function run_weapon_three_dialogs(me, npc, line1, line2, line3)
    local btn = me:dialog(npc, line1, { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return false
    end
    btn = me:dialog(npc, line2, { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return false
    end
    if btn == DIALOG_RESULT.PREV then
        return DIALOG_RESULT.PREV
    end
    me:dialog(npc, line3, { prev = false, next = false })
    return true
end

local function run_weapon_info_loop(me, npc)
    ::NPC_274_0010::
    local btn = me:dialog(npc, text('SCRIPT_NPC_274_6FE5B55E'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    while true do
        ::NPC_274_0011::
        local baekjin_blade_name = id2item(76):name()
        local dragon_tongue_staff_name = id2item(78):name()
        local true_immortal_staff_name = id2item(80):name()
        local white_flame_sword_name = id2item(33):name()
        local sky_piercer_halberd_name = id2item(36):name()
        local weapon_sel, weapon_lb = me:list(npc, text('SCRIPT_NPC_274_CBA658FF'), {
            text('SCRIPT_NPC_274_38AAAD7F', id2item(74):name()),
            text('SCRIPT_NPC_274_38AAAD7F', baekjin_blade_name),
            text('SCRIPT_NPC_274_38AAAD7F', dragon_tongue_staff_name),
            text('SCRIPT_NPC_274_38AAAD7F', true_immortal_staff_name),
            text('SCRIPT_NPC_274_F9E5589E', white_flame_sword_name),
            text('SCRIPT_NPC_274_F9E5589E', id2item(60009):name()),
            text('SCRIPT_NPC_274_F9E5589E', sky_piercer_halberd_name),
            text('SCRIPT_NPC_274_C0FB3FF1'),
        }, { prev = true })
        if weapon_lb == DIALOG_RESULT.QUIT then
            return
        end
        if weapon_lb == DIALOG_RESULT.PREV then
            goto NPC_274_0010
        end
        if weapon_sel == 8 then
            me:dialog(npc, text('SCRIPT_NPC_274_149F9241'), { prev = false, next = false })
            return
        end

        if weapon_sel == 1 then
            local r = run_weapon_three_dialogs(me, npc,
                text('SCRIPT_NPC_274_17862B72', id2item(74):name()),
                text('SCRIPT_NPC_274_60413A95', id2item(74):name()),
                text('SCRIPT_NPC_274_6AA7CE79', id2item(74):name()))
            if r == false then
                return
            end
        elseif weapon_sel == 2 then
            local r = run_weapon_three_dialogs(me, npc,
                text('SCRIPT_NPC_274_39F6021B', baekjin_blade_name, id2item(74):name()),
                text('SCRIPT_NPC_274_7AE3F46C', baekjin_blade_name, baekjin_blade_name),
                text('SCRIPT_NPC_274_ADA36979', baekjin_blade_name))
            if r == false then
                return
            end
        elseif weapon_sel == 3 then
            local r = run_weapon_three_dialogs(me, npc,
                text('SCRIPT_NPC_274_78BCCF65', dragon_tongue_staff_name),
                text('SCRIPT_NPC_274_F93473E5', dragon_tongue_staff_name, dragon_tongue_staff_name),
                text('SCRIPT_NPC_274_1E0C11BF'))
            if r == false then
                return
            end
        elseif weapon_sel == 4 then
            local r = run_weapon_three_dialogs(me, npc,
                text('SCRIPT_NPC_274_544464FC', true_immortal_staff_name, true_immortal_staff_name),
                text('SCRIPT_NPC_274_4CB1FFED', true_immortal_staff_name, true_immortal_staff_name),
                text('SCRIPT_NPC_274_4EB32B9D'))
            if r == false then
                return
            end
        elseif weapon_sel == 5 then
            if me:dialog(npc, text('SCRIPT_NPC_274_9C0376EC', white_flame_sword_name, white_flame_sword_name),
                    { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        elseif weapon_sel == 6 then
            if me:dialog(npc, text('SCRIPT_NPC_274_8A8F2496', id2item(60009):name(), white_flame_sword_name), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        else
            local r = run_weapon_three_dialogs(me, npc,
                text('SCRIPT_NPC_274_13ECA30F', sky_piercer_halberd_name, sky_piercer_halberd_name),
                text('SCRIPT_NPC_274_81EC541F'),
                text('SCRIPT_NPC_274_B7B72197'))
            if r == false then
                return
            end
        end
    end
end

return {
    on_click = function(me, npc)
        local sel, list_btn = me:list(npc, "zzzzzz", {
            text('SCRIPT_NPC_274_7945BF10'),
            "......",
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 1 then
            me:dialog(npc, "zzzzzzzz", { prev = false, next = false })
            return
        end

        if sel ~= 2 then
            return
        end

        local sel2, lb2 = me:list(npc, text('SCRIPT_NPC_274_A2726597', id2npc(274):name()), {
            text('SCRIPT_NPC_274_798D6F50', id2npc(274):name()),
            text('SCRIPT_NPC_274_A4803008'),
        }, { prev = false })
        if lb2 == DIALOG_RESULT.QUIT then
            return
        end

        if sel2 == 2 then
            me:dialog(npc, text('SCRIPT_NPC_274_D30B8525'), { prev = false, next = false })
            return
        end

        ::NPC_274_0003::
        local btn = me:dialog(npc, text('SCRIPT_NPC_274_A0EA7B14'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_274_0004::
        btn = me:dialog(npc, text('SCRIPT_NPC_274_63B2F667'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_274_0003
        end

        ::NPC_274_0005::
        local sel3, lb3 = me:list(npc, text('SCRIPT_NPC_274_CBA658FF'), {
            text('SCRIPT_NPC_274_C7A4D67D'),
            text('SCRIPT_NPC_274_579BF962'),
            text('SCRIPT_NPC_274_D5DEBDBB'),
            text('SCRIPT_NPC_274_72B6C8C7'),
        }, { prev = true })
        if lb3 == DIALOG_RESULT.QUIT then
            return
        end
        if lb3 == DIALOG_RESULT.PREV then
            goto NPC_274_0004
        end

        if sel3 == 4 then
            me:dialog(npc, text('SCRIPT_NPC_274_D30B8525'), { prev = false, next = false })
            return
        end

        if sel3 == 2 then
            run_pardon_placeholder(me, npc)
            return
        end

        if sel3 == 3 then
            run_nation_change(me, npc)
            return
        end

        run_weapon_info_loop(me, npc)
    end
}
