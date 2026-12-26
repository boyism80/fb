-- item: 신부여성비서

local server = require('lib.server')

return {
    on_activated = function(me, item)
        local maps = { '신부여북서주막', '신부여북동주막', '신부여서주막', '신부여동주막', '신부여남서주막' }

        math.randomseed(seed())
        local i = math.random(1, #maps)
        local map = maps[i]

        me:map(map, nil, server.item_cost('scripts/item/4025.lua', item:model():id()))
    end,

    on_before_warp = function(me, item_id)
        return server.pay_item(me, item_id)
    end,

    -- on_concast = function(me, item)
    -- end,

    -- on_init = function(model)
    -- end
}
