-- item: 산신의보물지도

local quest = require('lib.quest')

return {
    on_activated = function(me, item)
        local spot = quest.mountain_treasure_spot(me)
        if spot == 'got' then
            me:dialog(item:model(), text('SCRIPT_ITEM_10134_9347EA77', id2item(20157):name()), { prev = false, next = true })
        elseif spot ~= nil then
            me:dialog(item:model(), text('SCRIPT_ITEM_10134_BB0BFF5F', name2map(spot.map):model():name(), spot.x, spot.y),
                { prev = false, next = true })
        end
    end,

    -- on_concast = function(me, item)
    -- end,

    -- on_init = function(model)
    -- end
}
