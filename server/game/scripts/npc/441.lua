-- npc: 설원조합사4
local EQUIP_BY_CLASS = {
    ["전사"] = "장갑",
    ["도적"] = "팔찌",
    ["주술사"] = "반지",
    ["도사"] = "선류",
}

local function get_equip_name(me)
    local class_name = class2name(me:class(), me:promotion())
    if not class_name then
        return "장갑"
    end
    return EQUIP_BY_CLASS[class_name] or "장갑"
end

local function run_snow_helmet_info(me, npc)
    local d = me:dialog(npc, text('SCRIPT_NPC_441_E5C942F3'), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_4A706AE3'), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_BDE6808F'),
        { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_C7855613'), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end

    local sel, btn = me:list(npc, text('SCRIPT_NPC_441_C22C5407'), { text('SCRIPT_NPC_441_E9D3F7BE'), text('SCRIPT_NPC_441_2BB2D1B0') }, { prev = false })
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

    d = me:dialog(npc, text('SCRIPT_NPC_441_14380015'), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_F6E7A242'), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_809E809B'), { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end
    d = me:dialog(npc, text('SCRIPT_NPC_441_4799B1BB'),
        { prev = false, next = true })
    if d == DIALOG_RESULT.QUIT then
        return
    end

    sel, btn = me:list(npc, text('SCRIPT_NPC_441_DC774E0B'), { text('SCRIPT_NPC_441_ED1644E1'), text('SCRIPT_NPC_441_D50FE015') },
        { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_441_69BA98FE'), { prev = false, next = false })
        return
    end
    if sel == 1 then
        me:dialog(npc, text('SCRIPT_NPC_441_21A13A38'), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local d = me:dialog(npc, text('SCRIPT_NPC_441_0755C293'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        local equip = get_equip_name(me)
        local sel, btn = me:list(npc, text('SCRIPT_NPC_441_6EE95D45'), {
            text('SCRIPT_NPC_441_B29F8FB5'),
            "눈꽃" .. equip .. "에 대하여...",
            text('SCRIPT_NPC_441_536FF2AE'),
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
