-- item: 도삭산900층비서

local server = require('lib.server')

return {
    on_activated = function(me, item)
        me:map('도삭산900층주막', nil, server.item_cost('scripts/item/4018.lua', item:model():id()))
    end,

    on_before_warp = function(me, item_id)
        return server.pay_item(me, item_id)
    end,

    -- on_concast = function(me, item)
    -- end,

    -- on_init = function(model)
    -- end
}
