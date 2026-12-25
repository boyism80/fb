-- npc: 설원조합사4
local EQUIP_BY_CLASS = {
    [text('PROMOTION_NAME_WARRIOR_0')] = "장갑",
    [text('PROMOTION_NAME_ROGUE_0')] = "팔찌",
    [text('PROMOTION_NAME_MAGE_0')] = "반지",
    [text('PROMOTION_NAME_POET_0')] = "선류",
}

local function get_equip_name(me)
    local class_name = class2name(me:class(), me:promotion())
    if not class_name then
        return "장갑"
    end
    return EQUIP_BY_CLASS[class_name] or "장갑"
end

local function run_snow_helmet_info(me, npc)
    local d = me:dialog(npc, text('SCRIPT_NPC_441_F8E0D68C', id2item(4081):name()), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_FE235F03', id2item(4081):name()), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_D36A4E2E', id2item(4081):name()),
        { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_C7855613'), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end

    local sel, btn = me:list(npc, text('SCRIPT_NPC_441_C22C5407'), { text('SCRIPT_NPC_441_80A03029', id2item(4081):name()), text('SCRIPT_NPC_441_2BB2D1B0') }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_441_2BACFFCF'), { prev = false, next = false })
        return
    end
    if sel ~= 1 then
        return
    end

    local snowflake_ice_name = id2item(10733):name()
    d = me:dialog(npc, text('SCRIPT_NPC_441_7A4A357D', id2item(4081):name(), snowflake_ice_name), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_83A1536E', snowflake_ice_name), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_01B65A38', id2item(4081):name()), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_A8739B86', snowflake_ice_name, snowflake_ice_name, snowflake_ice_name),
        { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end

    sel, btn = me:list(npc, text('SCRIPT_NPC_441_AE776D22', id2item(4081):name(), snowflake_ice_name), { text('SCRIPT_NPC_441_ED1644E1'), text('SCRIPT_NPC_441_D50FE015') },
        { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_441_69BA98FE'), { prev = false, next = false })
        return
    end
    if sel == 1 then
        me:dialog(npc, text('SCRIPT_NPC_441_9FF1C68E', id2item(4081):name()), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local d = me:dialog(npc, text('SCRIPT_NPC_441_0755C293'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        local equip = get_equip_name(me)
        local sel, btn = me:list(npc, text('SCRIPT_NPC_441_920D5E4C', id2item(10733):name()), {
            text('SCRIPT_NPC_441_F0C42DCF', id2item(4081):name()),
            text('SCRIPT_NPC_441_F0C42DCF', name2item('눈꽃' .. equip):name()),
            text('SCRIPT_NPC_441_F0C42DCF', id2item(7031):name()),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            run_snow_helmet_info(me, npc)
            return
        end
        if sel == 2 or sel == 3 then
            me:dialog(npc, text('SCRIPT_NPC_441_18362549'), { prev = false, next = false })
        end
    end
}
