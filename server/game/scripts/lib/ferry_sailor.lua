local ferry_boat = require('lib.ferry_boat')
local npc_lib = require('lib.npc')
local server = require('lib.server')

local M = {}

local MIN_LEVEL = 21

local EVERY_TWO_HOURS = {
    home = 'SCRIPT_LIB_FERRY_DEPART_EVEN_HOURS',
    away = 'SCRIPT_LIB_FERRY_DEPART_ODD_HOURS',
}

local EVERY_HOUR = {
    home = 'SCRIPT_LIB_FERRY_DEPART_ON_HOUR',
    away = 'SCRIPT_LIB_FERRY_DEPART_HALF_HOUR',
}

local ROUTES = {
    [1744] = {
        classes = {
            { ticket = 20245, ticket_name = '부여-고균도승선권', cabin = 1745 },
        },
        places = { home = 'SCRIPT_LIB_FERRY_BUYEO', away = 'MAP_NAME_1596' },
        voyages = 12,
        departures = EVERY_TWO_HOURS,
    },
    [1746] = {
        classes = {
            { ticket = 20244, ticket_name = '고구려-고균도승선권', cabin = 1747 },
        },
        places = { home = 'SCRIPT_LIB_FERRY_GOGURYEO', away = 'MAP_NAME_1596' },
        voyages = 12,
        departures = EVERY_TWO_HOURS,
    },
    [1809] = {
        classes = {
            { ticket = 20239, ticket_name = '고구려-일본승선권', cabin = 6491 },
            { ticket = 20251, ticket_name = '고구려-일본1등승선권', cabin = 53154 },
            { ticket = 20240, ticket_name = '고구려-특등승선권', cabin = 53155 },
        },
        places = { home = 'SCRIPT_LIB_FERRY_GOGURYEO', away = 'SCRIPT_LIB_FERRY_JAPAN' },
        voyages = 12,
        departures = EVERY_TWO_HOURS,
    },
    [1822] = {
        classes = {
            { ticket = 20241, ticket_name = '부여-일본쾌속승선권', cabin = 6490 },
            { ticket = 20242, ticket_name = '부여-일본쾌속1등승선권', cabin = 53156 },
            { ticket = 20243, ticket_name = '부여-일본쾌속특등승선권', cabin = 25298 },
        },
        places = { home = 'SCRIPT_LIB_FERRY_BUYEO', away = 'SCRIPT_LIB_FERRY_JAPAN' },
        voyages = 24,
        departures = EVERY_HOUR,
    },
}

local function explain_schedule(me, npc, route, shore, origin, destination)
    local pages = {
        text('SCRIPT_LIB_FERRY_VOYAGES', origin, destination, route.voyages),
        text(route.departures[shore], destination),
        text('SCRIPT_NPC_194_7A57C0EE', destination),
        text('SCRIPT_NPC_194_E57A6B5A'),
    }

    local page = 1
    while pages[page] ~= nil do
        local last = page == #pages
        local button = me:dialog(npc, pages[page], { prev = page > 1 and not last, next = not last })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        page = button == DIALOG_RESULT.PREV and page - 1 or page + 1
    end
end

local function confirm_boarding(me, npc)
    while true do
        if me:dialog(npc, text('SCRIPT_NPC_194_1941B835'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return false
        end

        local selected, button = me:list(npc, text('SCRIPT_NPC_194_E17E7FCA'), {
            text('SCRIPT_NPC_194_F2FB6597'),
            text('SCRIPT_NPC_194_E830F5D4')
        }, { prev = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button ~= DIALOG_RESULT.PREV then
            if selected == 2 then
                me:dialog(npc, text('SCRIPT_NPC_194_7971A48A'), { prev = false, next = false })
            end
            return selected == 1
        end
    end
end

local function choose_class(me, npc, route)
    local classes = {}
    local names = {}
    for _, class in ipairs(route.classes) do
        if me:has_items(class.ticket_name, 1) then
            table.insert(classes, class)
            table.insert(names, id2item(class.ticket):name())
        end
    end

    if #classes == 0 then
        me:dialog(npc, text('SCRIPT_NPC_194_C1087BCC', id2item(route.classes[1].ticket):name()), { prev = false, next = false })
        return nil
    end
    if #classes == 1 then
        return classes[1]
    end

    local selected, button = me:list(npc, text('SCRIPT_LIB_FERRY_CHOOSE_TICKET'), names)
    if button == DIALOG_RESULT.QUIT then
        return nil
    end
    return classes[selected]
end

local function board(me, npc, map_id, route, shore, destination, script)
    if ferry_boat.shore(map_id) ~= shore then
        me:dialog(npc, text('SCRIPT_NPC_194_10DCBAEB'), { prev = false, next = false })
        return
    end
    if not confirm_boarding(me, npc) then
        return
    end

    if me:level() < MIN_LEVEL then
        me:dialog(npc, text('SCRIPT_NPC_194_50490645'), { prev = false, next = false })
        return
    end
    local class = choose_class(me, npc, route)
    if class == nil then
        return
    end
    local cabin = id2map(class.cabin)
    if cabin == nil then
        return
    end

    if me:dialog(npc, text('SCRIPT_NPC_194_F104C5ED'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
        return
    end
    if me:dialog(npc, text('SCRIPT_NPC_194_AB609256', destination), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
        return
    end

    if ferry_boat.shore(map_id) ~= shore then
        me:dialog(npc, text('SCRIPT_NPC_194_2F3606D0'), { prev = false, next = false })
        return
    end
    me:map(cabin, { math.random(2, 15), 7 },
        server.item_cost(script, class.ticket_name, 1, ITEM_DELETE_TYPE.GIVE))
end

function M.greet(me, npc, map_id, script)
    local route = ROUTES[map_id]
    local shore = ferry_boat.nearest_shore(map_id, npc:position())
    local other = shore == ferry_boat.SHORE.HOME and ferry_boat.SHORE.AWAY or ferry_boat.SHORE.HOME
    local origin = text(route.places[shore])
    local destination = text(route.places[other])

    local options = { text('SCRIPT_NPC_194_72E81D07'), text('SCRIPT_NPC_194_D992707C') }
    if shore == ferry_boat.SHORE.AWAY then
        options[3] = text('SCRIPT_LIB_FERRY_BUY_TICKET')
    end

    local selected, button = me:list(npc, text('SCRIPT_NPC_194_FF3AFDB8'), options)
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if selected == 1 then
        explain_schedule(me, npc, route, shore, origin, destination)
    elseif selected == 2 then
        board(me, npc, map_id, route, shore, destination, script)
    elseif selected == 3 then
        npc_lib.show_sell_menu(me, npc)
    end
end

return M
