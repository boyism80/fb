-- npc: 소소
local HAIR_STYLE_TIERS = {
    { text('SCRIPT_NPC_63_4F548F7D'), 10000, 1, 19 },
    { text('SCRIPT_NPC_63_EF025DB4'), 50000, 20, 24 },
    { text('SCRIPT_NPC_63_13464821'), 100000, 25, 98 },
}

local DYE_OPTIONS = {
    { text('SCRIPT_NPC_63_4B0EB67B'), 100 },
    { text('SCRIPT_NPC_63_3B2DAAD5'), 100 },
    { text('SCRIPT_NPC_63_C3489F2E'), 100 },
    { text('SCRIPT_NPC_63_BE905AF2'), 100 },
    { text('SCRIPT_NPC_63_836D627A'), 100 },
    { text('SCRIPT_NPC_63_3E6DA6DD'), 100 },
    { text('SCRIPT_NPC_63_B231B9CB'), 100 },
    { text('SCRIPT_NPC_63_D7A3B2E9'), 100 },
    { text('SCRIPT_NPC_63_94B727C0'), 100 },
    { text('SCRIPT_NPC_63_690F5FC3'), 500 },
    { text('SCRIPT_NPC_63_12883737'), 500 },
    { text('SCRIPT_NPC_63_01FA165A'), 500 },
    { text('SCRIPT_NPC_63_60D2B70C'), 500 },
    { text('SCRIPT_NPC_63_87AE57CE'), 500 },
    { text('SCRIPT_NPC_63_E5890D2C'), 500 },
    { text('SCRIPT_NPC_63_A4C94B6E'), 500 },
    { text('SCRIPT_NPC_63_D9F9985A'), 500 },
    { text('SCRIPT_NPC_63_2C8674A4'), 500 },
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
        local msg = text('SCRIPT_NPC_63_B44B3063', label)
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
        { prev = false, next = true })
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
        local index, button = me:pursuit(npc, text('SCRIPT_NPC_63_4F604C01'), {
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
