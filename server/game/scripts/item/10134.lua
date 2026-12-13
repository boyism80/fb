-- item: 산신의보물지도

local quest = require('lib.quest')

return {
    on_activated = function(me, item)
        local spot = quest.mountain_treasure_spot(me)
        if spot == 'got' then
            me:dialog(item:model(), text('SCRIPT_ITEM_10134_9347EA77', id2item(20157):name()), { prev = false, next = true })
        elseif spot ~= nil then
            me:dialog(item:model(), text('SCRIPT_ITEM_10134_BB0BFF5F', spot.map, spot.x, spot.y),
                { prev = false, next = true })
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
