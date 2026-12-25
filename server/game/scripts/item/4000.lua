-- item: 노란비서

-- Yellow Note use script

local server = require('lib.server')

return {
    on_activated = function(me, item)
        server.warp_to_return_map(me, server.item_cost('scripts/item/4000.lua', item:model():id()))
    end,

    on_before_warp = function(me, item_id)
        return server.pay_item(me, item_id)
    end,

    -- on_concast = function(me, item)
    -- end,

    -- on_init = function(model)
    -- end
}
