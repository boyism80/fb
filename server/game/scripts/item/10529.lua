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
            if me:ask_visit() ~= true then
                me:message(text('SCRIPT_ITEM_10529_1B9244A5', m.spouse_name))
            end
            return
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

    on_ask = function(spouse)
        local map = spouse:map()
        if map == nil or map:instance() then
            return
        end

        local x, y = spouse:position()
        local new_x, new_y, direction = spell.teleport_lookup(spouse, map, x, y, spouse:direction())
        return map:model():id(), new_x, new_y, direction
    end,

    on_answer = function(me, map_id, x, y, direction)
        if map_id == nil then
            return me:message(text('SCRIPT_ITEM_10529_5BD208AB'))
        end

        local map = id2map(map_id)
        if not spell.teleportable(me, me, map) then
            return me:message(text('SCRIPT_ITEM_10529_C04C0BEB'))
        end

        me:direction(direction)
        me:map(map, x, y)
    end,

    -- on_concast = function(me, item)
    -- end,

    -- on_init = function(model)
    -- end
}
