-- spell: 절망
-- 절망 캐스팅
local spell = require('lib.spell')

-- 절망 버프 효과

-- 절망 버프 해제 효과

-- 절망 지속 효과

return {
    on_cast = function(me, you, sp)
        local mp = 80
        local sound = 71
        local effect = 14
        local buff_time = 10
        if me:is(OBJECT_TYPE.MOB) then
            spell.mob_debuff(me, you, sp, { time = 10, delay = 60, sound = sound, effect = effect, resist = { RESIST.DESPAIR, RESIST.BLIND } })
            return
        end
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect, resist = { RESIST.DESPAIR, RESIST.BLIND } })
        if target then
            target:buff(sp, buff_time, me)
        end
    end,

    on_buff = function(me, sp)
        me:add_cc(CROWD_CONTROL.SIGHT)
    end,

    on_unbuff = function(me, sp)
        me:remove_cc(CROWD_CONTROL.SIGHT)
    end,

    -- on_concast = function(me, sp)
    -- end
}
