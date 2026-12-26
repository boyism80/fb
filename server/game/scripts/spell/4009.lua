-- spell: 혼마술
-- 혼마술 캐스팅
local spell = require('lib.spell')

-- 혼마술 버프 효과

-- 혼마술 버프 해제 효과

return {
    on_cast = function(me, you, sp)
        local mp = 40
        local sound = 79
        local effect = 39
        local buff_time = 425
        if me:is(OBJECT_TYPE.MOB) then
            spell.mob_debuff(me, you, sp, { time = 60, delay = 60, sound = sound, effect = effect })
            return
        end
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect })
        if target then
            target:buff(sp, buff_time, me)
        end
    end,

    on_buff = function(me, sp)
        me:buff_defense(me:buff_defense() + 50)
    end,

    on_unbuff = function(me, sp)
        me:buff_defense(me:buff_defense() - 50)
    end,

    -- on_concast = function(me, sp)
    -- end
}
