-- spell: 무영보법
-- 무영보법 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        local mp = 30
        local sound = 24
        local effect = 20
        local buff_time = 540
        if spell.buff_cast(me, me, sp, { mp = mp, sound = sound, effect = effect }) then
            me:buff(sp, buff_time)
        end
    end,

    on_buff = function(me, sp)
        me:buff_speed(me:buff_speed() + 1)
    end,

    on_unbuff = function(me, sp)
        me:buff_speed(me:buff_speed() - 1)
    end,

    -- on_concast = function(me, sp)
    -- end
}
