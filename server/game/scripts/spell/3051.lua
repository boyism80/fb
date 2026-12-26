-- spell: 저주
-- 저주 캐스팅
local spell = require('lib.spell')

-- 저주 버프 효과

-- 저주 버프 해제 효과

return {
    on_cast = function(me, you, sp)
        local mp = 30
        local sound = 69
        local effect = 13
        local buff_time = 185
        if me:is(OBJECT_TYPE.MOB) then
            spell.mob_debuff(me, you, sp, { time = 60, delay = 60, sound = sound, effect = effect, resist = RESIST.CURSE })
            return
        end
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect, resist = RESIST.CURSE })
        if target then
            target:buff(sp, buff_time, me)
        end
    end,

    on_buff = function(me, sp)
        me:buff_defense(me:buff_defense() + 30)
    end,

    on_unbuff = function(me, sp)
        me:buff_defense(me:buff_defense() - 30)
    end,

    -- on_concast = function(me, sp)
    -- end
}
