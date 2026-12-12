-- npc: 백룡장
local function run_pardon_placeholder(me, npc)
    me:dialog(npc, text('SCRIPT_NPC_274_B06664F0'), { prev = false, next = false })
end

local function run_nation_change(me, npc)
    local nation = me:nation()
    local target_name, target_nation, cost
    if nation == NATION.GOGURYEO then
        target_name = "부여"
        target_nation = NATION.BUYEO
        cost = 300000
    elseif nation == NATION.BUYEO then
        target_name = "고구려"
        target_nation = NATION.GOGURYEO
        cost = 30000
    else
        me:dialog(npc, text('SCRIPT_NPC_274_D30B8525'), { prev = false, next = false })
        return true
    end
    local cost_msg = (cost == 300000) and "삼십만전" or "삼만전"
    ::NPC_274_0001::
    local btn = me:dialog(npc, text('SCRIPT_NPC_274_A8E13B5D'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    ::NPC_274_0002::
    local sel4, lb4 = me:list(npc, text('SCRIPT_NPC_274_30B3DFE5', cost_msg, target_name), {
        target_name .. " 국적을 얻게 해주십시요.",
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
        local weapon_sel, weapon_lb = me:list(npc, text('SCRIPT_NPC_274_CBA658FF'), {
            text('SCRIPT_NPC_274_A557071D'),
            text('SCRIPT_NPC_274_03BE7BCA'),
            text('SCRIPT_NPC_274_8378AC09'),
            text('SCRIPT_NPC_274_E42CC817'),
            text('SCRIPT_NPC_274_6E1844CB'),
            text('SCRIPT_NPC_274_8487AC3B'),
            text('SCRIPT_NPC_274_B51BC5B8'),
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
                text('SCRIPT_NPC_274_89D8F16B'),
                text('SCRIPT_NPC_274_5EB34F3D'),
                "그대가 만약 강해지고 싶다면 한번 진성검을 만들어보게나...")
            if r == false then
                return
            end
        elseif weapon_sel == 2 then
            local r = run_weapon_three_dialogs(me, npc,
                text('SCRIPT_NPC_274_ACD52B9B'),
                text('SCRIPT_NPC_274_18347E80'),
                "그대가 만약 강해지고 싶다면 한번 백진도를 만들어보게나...")
            if r == false then
                return
            end
        elseif weapon_sel == 3 then
            local r = run_weapon_three_dialogs(me, npc,
                text('SCRIPT_NPC_274_19E657CB'),
                text('SCRIPT_NPC_274_636FA90D'),
                "그대가 만약 가장 강한 주술사가 되고 싶다면 한번 만들어보게나...")
            if r == false then
                return
            end
        elseif weapon_sel == 4 then
            local r = run_weapon_three_dialogs(me, npc,
                text('SCRIPT_NPC_274_4F550476'),
                text('SCRIPT_NPC_274_864526F6'),
                "그대가 만약 가장 강한 도사가 되고 싶다면 한번 만들어보게나...")
            if r == false then
                return
            end
        elseif weapon_sel == 5 then
            me:dialog(npc, text('SCRIPT_NPC_274_273A3E48'),
                { prev = false, next = false })
        elseif weapon_sel == 6 then
            me:dialog(npc, text('SCRIPT_NPC_274_931F95B5'), { prev = false, next = false })
        else
            local r = run_weapon_three_dialogs(me, npc,
                text('SCRIPT_NPC_274_7B80555E'),
                text('SCRIPT_NPC_274_81EC541F'),
                "자네가 귀한 술을 가지고, 그 대장장이를 찾아가기만 한다면, 아마도 만들어 줄 지도 모르지...")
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

        local sel2, lb2 = me:list(npc, text('SCRIPT_NPC_274_6361BE84'), {
            text('SCRIPT_NPC_274_90CC8517'),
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
