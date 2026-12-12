-- spell: 쇄혼비무
-- 쇄혼비무 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        local map = me:map()
        if map == nil then
            return
        end

        local hp = me:hp() * 2 // 3
        local mp = 350
        local effect = 97
        local sound = 100
        local damage = me:hp() * 3
        local message = text('SCRIPT_SPELL_1019_06400512')
        local delay = 30
        if me:is(OBJECT_TYPE.CHARACTER) then
            local error = me:assert(STATE.GHOST, STATE.RIDING)
            if error ~= nil then
                me:message(error)
                return
            end
        end

        if me:mp() < mp then
            spell.message_mp_lack(me)
            return false
        end
        me:mp_down(mp)

        for i = 1, 3 do
            if not map:movable(me, i) then
                return spell.failed_attack(me, sp, delay)
            end
        end

        local nears = spell.nears_exclude_item(me)
        local x, y = me:position()
        local direction = me:direction()
        local front = spell.front_obj(x, y, direction, 4, nears)
        if front == nil then
            return spell.failed_attack(me, sp, delay)
        end

        if direction == DIRECTION.LEFT then
            x = x - 3
        elseif direction == DIRECTION.RIGHT then
            x = x + 3
        elseif direction == DIRECTION.TOP then
            y = y - 3
        else
            y = y + 3
        end
        me:position(x, y)

        spell.attack_cast(me, front, sp, { hp = hp, mp = 0, damage = damage, message = message, sound = sound, effect = effect, delay = delay })
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
