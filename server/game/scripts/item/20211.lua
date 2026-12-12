-- item: 파란열쇠

return {
    on_activated = function(me, item)
        local map = me:map()
        local door = map:door(me)
        if door == nil then
            return
        end

        local locked = door:lock(not door:locked())
        if locked then
            me:message(text('MESSAGE_DOOR_LOCK'))
        else
            me:message(text('MESSAGE_DOOR_OPEN'))
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
