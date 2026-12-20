-- spell: 환기
-- 환기 캐스팅
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:concast('on_concast')
    end,

    on_cast = function(me, sp)
        local mp = 300
        local buff_time = 20
        local delay = 100
        if spell.buff_cast(me, me, sp, { mp = mp }) then
            me:buff(sp, buff_time, me)
            if me:is(OBJECT_TYPE.CHARACTER) then
                me:spell(sp):delay(delay)
            end
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    on_unbuff = function(me, sp)
    end,

    on_concast = function(me, caster, buff)
        me:effect(70)
        me:sound(2)
        local heal = math.max(1, me:base_mp() // 100)
        me:heal(heal)
    end
}
