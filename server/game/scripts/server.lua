-- C++ entry points: F1/F2 menu, sky maze warps, 길림신전 warp (see click.cpp, move.cpp).
local enum = require('lib.enum')
local storage = require('lib.storage')
local marketplace = require('lib.marketplace')
local matchmaking = require('lib.matchmaking')
local grant_storage = require('lib.grant_storage')
local sky_maze = require('lib.sky_maze')

local GUILLIM = 1763
local TEMPLE_EXITS = {
    [151] = { 214, 95 },
    [152] = { 117, 210 },
    [153] = { 16, 129 },
    [154] = { 144, 8 },
}

return {
    on_f1_event = function(me)
        local npc = id2npc(0)

        ::F1_MENU::
        local menu = { text('SCRIPT_SERVER_17DC6AF9'), text('SCRIPT_SERVER_0142DA33'), text('SCRIPT_SERVER_FFFD22F0') }
        if me:role() >= ROLE.ADMIN then
            table.insert(menu, text('SCRIPT_SERVER_5FB20737'))
        end

        local selected, button = me:pursuit(npc, text('SCRIPT_SERVER_B4DE106F'), menu)
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if selected == 1 then
            if storage.handle(me, npc) == false then
                return
            end
        elseif selected == 2 then
            if marketplace.handle(me, npc) == false then
                return
            end
        elseif selected == 3 then
            if matchmaking.handle(me, npc) == false then
                return
            end
        elseif selected == 4 then
            if grant_storage.handle(me, npc) == false then
                return
            end
        end

        goto F1_MENU
    end,

    on_parcel = function(me)
        storage.handle(me, id2npc(0))
    end,

    on_f2_event = function(me)
        local npc = id2npc(0)
        local button = me:dialog(npc, text('SCRIPT_SERVER_3C32821E'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end,

    on_warp_sky_maze = function(me)
        return sky_maze.warp(me, sky_maze.NORMAL)
    end,

    on_warp_pk_sky_maze = function(me)
        return sky_maze.warp(me, sky_maze.PK)
    end,

    on_map_guillim_temple = function(me)
        local exit = TEMPLE_EXITS[me:map():model():id()]
        local offers = {
            { take_id = 20080, reward_id = 20076 },
            { take_id = 20081, reward_id = 20247 },
            { take_id = 20082, reward_id = 20075 },
            { take_id = 20108, reward_id = 20246 },
        }
        local selected, button = me:list(me, text('SCRIPT_SERVER_A5AFAEDB'), { text('SCRIPT_SERVER_5911EEFA'), text('SCRIPT_SERVER_DB5F92C6') })
        if selected == 1 then
            return
        end

        if selected == 2 then
            selected, button = me:list(me, text('SCRIPT_SERVER_22E4B55D'),
                { id2item(20080):name(), text('SCRIPT_SERVER_64BEFA62'), id2item(20082):name(), id2item(20108):name() })
            if selected == nil then
                return
            end
            local offer = offers[selected]
            if offer == nil then
                return
            end
            local take_model = id2item(offer.take_id)
            local reward_model = id2item(offer.reward_id)
            if take_model == nil or reward_model == nil then
                return
            end
            if not me:has_items(take_model:name(), 1, { locale = locale() }) then
                me:dialog(nil, text('SCRIPT_SERVER_9EC3B333'), { prev = false, next = false })
                me:map(id2map(GUILLIM), exit)
                return
            end

            if me:dialog(nil, text('SCRIPT_SERVER_EBE49057'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = { [take_model] = 1 } },
                { ['item'] = { [reward_model] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(nil, text('SCRIPT_SERVER_9EC3B333'), { prev = false, next = false })
                me:map(id2map(GUILLIM), exit)
                return
            end
            if code ~= enum.exchange_result.OK then
                return
            end
            if selected == 1 then
                if me:dialog(nil, text('SCRIPT_SERVER_D2051782'),
                        { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                if me:dialog(nil, text('SCRIPT_SERVER_4C80733B'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(nil, text('SCRIPT_SERVER_B0767E91'), { prev = false, next = false })
            elseif selected == 2 then
                if me:dialog(nil, text('SCRIPT_SERVER_5AE8E7E1', text('MAP_NAME_1763')), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(nil, text('SCRIPT_SERVER_D8AD5041', id2mob(1048):name()), { prev = false, next = false })
            elseif selected == 3 then
                if me:dialog(nil, text('SCRIPT_SERVER_8EDD661B'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                if me:dialog(nil, text('SCRIPT_SERVER_DC711B58'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(nil, text('SCRIPT_SERVER_1D7EB3FF'), { prev = false, next = false })
            elseif selected == 4 then
                if me:dialog(nil, text('SCRIPT_SERVER_71469085', text('MAP_NAME_1763')), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                if me:dialog(nil, text('SCRIPT_SERVER_F02747DD'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(nil, text('SCRIPT_SERVER_92B864F4'), { prev = false, next = false })
            end
        end
    end
}
