-- npc: 소소
local HAIR_STYLE_TIERS = {
    { '1만전', 10000, 1, 19 },
    { '5만전', 50000, 20, 24 },
    { '10만전', 100000, 25, 98 },
}

local DYE_OPTIONS = {
    { '원래 색깔로 돌려주세요.', 100 },
    { '녹색', 100 },
    { '감청색', 100 },
    { '회갈색', 100 },
    { '적갈색', 100 },
    { '황토색', 100 },
    { '연보라색', 100 },
    { '보라색', 100 },
    { '바다색', 100 },
    { '흰색(500전)', 500 },
    { '귤색(500전)', 500 },
    { '짙은곤색(500전)', 500 },
    { '회색(500전)', 500 },
    { '오렌지색(500전)', 500 },
    { '갈색(500전)', 500 },
    { '연갈색(500전)', 500 },
    { '짙은회색(500전)', 500 },
    { '밝은회색(500전)', 500 },
}

local function hair_tier_menu()
    local menu = {}
    for i, tier in ipairs(HAIR_STYLE_TIERS) do
        menu[i] = tier[1]
    end
    return menu
end

local function do_hair_style(me, npc)
    local tier_menu = hair_tier_menu()
    local tier_sel = me:list(npc, text('SCRIPT_NPC_63_479E20AE'), tier_menu, { prev = false })
    if tier_sel == nil or tier_sel < 1 or tier_sel > #HAIR_STYLE_TIERS then
        return
    end

    local tier = HAIR_STYLE_TIERS[tier_sel]
    local label, price, face_min, face_max = tier[1], tier[2], tier[3], tier[4]
    local face = face_min
    local hair_color = me:color()

    while true do
        local appearance = {
            ['hair'] = face,
            ['hair_color'] = hair_color,
        }
        local msg = '이 모습으로 바꾸시겠습니까?\n\n비용은 ' .. label .. ' 입니다.'
        local sel = me:list(appearance, msg, { text('SCRIPT_NPC_63_8155837F'), text('SCRIPT_NPC_63_BD8B9138') }, { prev = false })
        if sel == nil then
            return
        end

        if sel == 1 then
            if me:consume({ money = price }) ~= true then
                me:dialog(npc, text('SCRIPT_NPC_63_7976C5E7', (price - me:money())), { prev = false, next = false })
                return
            end
            me:hair(face)
            me:dialog(npc, text('SCRIPT_NPC_63_ADF2D6F9'), { prev = false, next = false })
            return
        end

        if sel == 2 then
            face = face + 1
            if face <= face_max then
            else
                local again = me:list(npc, text('SCRIPT_NPC_63_5423EF19'), {
                    text('MESSAGE_YES'),
                    text('MESSAGE_NO'),
                }, { prev = false })
                if again == nil then
                    return
                end
                if again == 1 then
                    face = face_min
                else
                    return
                end
            end
        end
    end
end

local function do_hair_dye(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_63_34120538'),
        { prev = false, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local dye_menu = {}
    for i, opt in ipairs(DYE_OPTIONS) do
        dye_menu[i] = opt[1]
    end
    local choice = me:list(npc, text('SCRIPT_NPC_63_C208AA9A'), dye_menu, { prev = false })
    if choice == nil or choice < 1 or choice > #DYE_OPTIONS then
        return
    end

    local color_index = choice
    local cost = DYE_OPTIONS[choice][2]
    if me:consume({ money = cost }) ~= true then
        me:dialog(npc, text('SCRIPT_NPC_63_7976C5E7', (cost - me:money())), { prev = false, next = false })
        return
    end

    me:color(color_index)
    me:dialog(npc, text('SCRIPT_NPC_63_061E5E52'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local index, button = me:pursuit(npc, '안녕하세요. 어떻게 오셨나요?', {
            text('SCRIPT_NPC_63_F17CD7B6'),
            text('SCRIPT_NPC_63_983DE26E'),
        })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if index == 1 then
            do_hair_style(me, npc)
        elseif index == 2 then
            do_hair_dye(me, npc)
        end
    end
}
