-- spell: 지옥무영
local spell = require('lib.spell')

local BUFF_TIME = 40
local MP = 390
local DELAY = 180
local SOUND = 39
local EFFECT = 11

local function spawn_points(me, map)
    local x, y = me:position()
    local candidates = {
        { x - 1, y, DIRECTION.RIGHT },
        { x + 1, y, DIRECTION.LEFT },
        { x, y - 1, DIRECTION.BOTTOM },
        { x, y + 1, DIRECTION.TOP },
        { x - 1, y - 1, DIRECTION.RIGHT },
        { x + 1, y - 1, DIRECTION.LEFT },
        { x - 1, y + 1, DIRECTION.RIGHT },
        { x + 1, y + 1, DIRECTION.LEFT },
    }

    local points = {}
    for _, candidate in ipairs(candidates) do
        local cx, cy, direction = candidate[1], candidate[2], candidate[3]
        if cx >= 0 and cy >= 0 and cx < map:width() and cy < map:height() and map:movable(me, cx, cy) then
            table.insert(points, { x = cx, y = cy, direction = direction })
            if #points >= 3 then
                break
            end
        end
    end
    return points
end

return {
    on_cast = function(me, sp)
        local map = me:map()
        if map == nil then
            return
        end

        if not me:is(OBJECT_TYPE.CHARACTER) then
            return
        end

        if me:mp() < MP then
            spell.message_mp_lack(me)
            return
        end

        local points = spawn_points(me, map)
        if #points == 0 then
            me:message(text('SCRIPT_SPELL_2028_27DFA4FF'))
            return
        end

        if me:isbuff('지옥무영') then
            me:unbuff('지옥무영')
        else
            me:clear_clones()
        end

        local spawned = 0
        for _, point in ipairs(points) do
            local clone = me:spawn_clone('지옥무영', point.x, point.y)
            if clone ~= nil then
                clone:direction(point.direction)
                spawned = spawned + 1
            end
        end

        if spawned == 0 then
            me:message(text('SCRIPT_SPELL_2028_27DFA4FF'))
            return
        end

        if not spell.buff_cast(me, me, sp, { mp = MP, sound = SOUND, effect = EFFECT }) then
            me:clear_clones()
            return
        end

        me:buff(sp, BUFF_TIME)
        me:spell(sp):delay(DELAY)
    end,

    on_unbuff = function(me, sp)
        if me:is(OBJECT_TYPE.CHARACTER) then
            me:clear_clones()
        end
    end,
}
