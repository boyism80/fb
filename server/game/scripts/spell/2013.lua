-- spell: 분신
-- 분신 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        local mp = 0
        local sound = 39
        local effect = 11
        local buff_time = 625
        if spell.buff_cast(me, me, sp, { mp = mp, sound = sound, effect = effect }) then
            me:buff(sp, buff_time)
        end
    end,

    on_buff = function(me, sp)
        me:damage_rate(me:damage_rate() + 1000)
    end,

    on_unbuff = function(me, sp)
        me:damage_rate(me:damage_rate() - 1000)
    end,

    -- on_concast = function(me, sp)
    -- end
}
