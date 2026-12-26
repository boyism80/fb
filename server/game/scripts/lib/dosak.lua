local M = {}

local SHOP_MAPS = { [25158] = true, [25162] = true }

local INN_MAP = 1034

local function in_shop(me)
    local map = me:map()
    return map ~= nil and SHOP_MAPS[map:model():id()] == true
end

local function leave(me, npc)
    local selected, button = me:list(npc, text('SCRIPT_LIB_DOSAK_D9CF9EC0'),
        { text('SCRIPT_LIB_DOSAK_75FC5672'), text('SCRIPT_LIB_DOSAK_DB59560D') }, { prev = false })
    if button == DIALOG_RESULT.QUIT or selected ~= 1 then
        return
    end

    button = me:dialog(npc, text('SCRIPT_LIB_DOSAK_C797B9DB'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT or not in_shop(me) then
        return
    end

    local inn = id2map(INN_MAP)
    if inn then
        me:map(inn, { 14, 14 })
    end
end

function M.with_exit(me, menu)
    if in_shop(me) then
        table.insert(menu, { text('SCRIPT_LIB_DOSAK_0020377F'), leave })
    end
    return menu
end

return M
