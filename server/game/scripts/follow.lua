local castle = require('lib.castle')
local spell = require('lib.spell')

return {
    on_appear = function(me, name)
        local direction = me:direction()
        local ch = name2ch(name, me)
        if ch ~= nil then
            local x, y = me:position()
            local other_x, other_y = ch:position()
            if other_x < x then
                direction = DIRECTION.LEFT
            elseif other_x > x then
                direction = DIRECTION.RIGHT
            elseif other_y < y then
                direction = DIRECTION.TOP
            elseif other_y > y then
                direction = DIRECTION.BOTTOM
            end
        end

        me:direction(direction)
        me:sound(29)
        me:effect(16)
        me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
        spell.message_learned(me, id2spell(3))
    end,

    on_spectate = function(me, name, watching)
        if watching then
            me:message(text('SCRIPT_LIB_COMMAND_2C6D641E', name))
        else
            me:message(text('SCRIPT_LIB_COMMAND_FF1E1ADE'))
        end
    end,

    on_return = function(me, name)
        me:message(text('SCRIPT_FOLLOW_RETURN', name))
    end,

    on_summon = function(me, map_id)
        return castle.occupyable(me, id2map(map_id))
    end,
}
