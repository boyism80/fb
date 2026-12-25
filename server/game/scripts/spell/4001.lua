-- spell: 소혼강신
-- 소혼강신 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, message)
        local map = me:map()
        if map == nil then
            return
        end

        local spawnables = {
            [id2mob(321):name()] = 68,
            [id2mob(17):name()] = 75,
            [id2mob(325):name()] = 80,
            [id2mob(346):name()] = 90
        }

        local required_lv = spawnables[message]
        local level = me:level()
        if required_lv == nil or required_lv > level then
            me:message(text('SCRIPT_SPELL_4001_B845A8E2'))
            for name, lv in pairs(spawnables) do
                if level >= lv then
                    me:message(name)
                end
            end
            return
        end

        if not map:spawnable_summon() then
            return me:message(text('SCRIPT_SPELL_4001_516A8965'))
        end

        local mp = 30
        local sound = 81
        local effect = nil
        if not spell.cast(me, me, sp, { mp = mp, sound = sound, effect = effect }) then
            return
        end

        local x, y = me:position()
        local direction = DIRECTION.BOTTOM
        if x > 0 and map:movable(me, x - 1, y) then
            x = x - 1
            direction = DIRECTION.RIGHT
        elseif x < map:width() and map:movable(me, x + 1, y) then
            x = x + 1
            direction = DIRECTION.LEFT
        elseif y > 0 and map:movable(me, x, y - 1) then
            y = y - 1
            direction = DIRECTION.BOTTOM
        elseif y < map:width() and map:movable(me, x, y + 1) then
            y = y + 1
            direction = DIRECTION.TOP
        end
        local mob = me:spawn_mob(message, x, y, { locale = locale() })
        if mob == nil then
            return me:message(text('SCRIPT_SPELL_4001_516A8965'))
        end
        mob:direction(direction)
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
