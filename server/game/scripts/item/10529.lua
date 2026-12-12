-- item: 사랑호출기

local spell = require('lib.spell')

return {
    on_activated = function(me, item)
        local m = me:marriage()
        if not m.married then
            return me:message(text('SCRIPT_ITEM_10529_7F635436'))
        end

        local spouse = id2ch(m.spouse_id, me)
        if spouse == nil then
            return me:message(text('SCRIPT_ITEM_10529_1B9244A5', m.spouse_name))
        end

        local map = spouse:map()
        if map == nil then
            return me:message(text('SCRIPT_ITEM_10529_5BD208AB'))
        end
        if not spell.teleportable(me, me, map) then
            return me:message(text('SCRIPT_ITEM_10529_C04C0BEB'))
        end

        local x, y = spouse:position()
        local direction = me:direction()
        local new_x, new_y, direction = spell.teleport_lookup(me, map, x, y, direction)
        me:map(map, new_x, new_y, {
            after = {
                script = 'scripts/item/10529.lua',
                func = 'on_arrive',
                args = { direction },
            },
        })
    end,

    on_arrive = function(me, direction)
        me:direction(direction)
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
