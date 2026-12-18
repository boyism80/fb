-- spell: 포효검황
-- 포효검황 캐스팅
local spell = require('lib.spell')

local function roar_damage(power, x, y, obj)
    local ox, oy = obj:position()
    local square = (ox - x) * (ox - x) + (oy - y) * (oy - y)
    local steps = 0
    while steps * steps < square do
        steps = steps + 1
    end
    return math.max(0, power * (11 - steps) // 10)
end

return {
    on_cast = function(me, sp)
        local power = me:hp()
        local x, y = me:position()
        local hp = power // 2
        local mp = 600
        local sound = 101
        local effect = 85
        local delay = 180

        local targets = {}
        for _, obj in pairs(me:nears(OBJECT_TYPE.LIFE, 8, 7)) do
            if roar_damage(power, x, y, obj) > 0 then
                table.insert(targets, obj)
            end
        end
        local damage = function(obj)
            return roar_damage(power, x, y, obj)
        end

        if spell.damage_area(me, targets, sp, { damage = damage, hp = hp, mp = mp, sound = sound, effect = { me = effect }, physical = true }) and me:is(OBJECT_TYPE.CHARACTER) then
            me:spell(sp):delay(delay)
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
