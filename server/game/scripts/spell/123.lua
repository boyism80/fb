-- spell: 사성선풍각
-- 사성선풍각 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        local damage = 1064
        local mp = 1050
        local sound = 8
        local effect = 190
        local delay = 2
        if spell.damage_near_target(me, you, sp, { damage = damage, mp = mp, sound = sound, effect = effect }) and me:is(OBJECT_TYPE.CHARACTER) then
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
