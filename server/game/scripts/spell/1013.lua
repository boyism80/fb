-- spell: 진백호령
-- 진백호령 캐스팅
local spell = require('lib.spell')

-- 진백호령 버프 효과

-- 진백호령 버프 해제 효과

return {
    on_cast = function(me, sp)
        local mp = 480
        local sound = 89
        local effect = 57
        local buff_time = 10
        local delay = 60

        if not spell.buff_cast(me, me, sp, { mp = mp, sound = sound, effect = effect }) then
            return
        end
        me:buff(sp, buff_time)
        if me:is(OBJECT_TYPE.CHARACTER) then
            me:spell(sp):delay(delay)
        end
    end,

    on_buff = function(me, sp)
        me:skill_damage_rate(me:skill_damage_rate() + 500)
    end,

    on_unbuff = function(me, sp)
        me:skill_damage_rate(me:skill_damage_rate() - 500)
    end,

    -- on_concast = function(me, sp)
    -- end
}
