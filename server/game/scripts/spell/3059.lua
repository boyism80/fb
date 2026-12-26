-- spell: 중독
-- 중독 캐스팅
local spell = require('lib.spell')

-- 중독 버프 효과
-- 중독 버프 해제 효과
-- 중독 지속 효과

return {
    on_init = function(model)
        model:concast('on_concast')
    end,

    on_cast = function(me, you, sp)
        local mp = 30
        local sound = 68
        local effect = 14
        local buff_time = 30
        if me:is(OBJECT_TYPE.MOB) then
            spell.mob_debuff(me, you, sp, { time = 15, delay = 60, sound = sound, effect = effect, resist = RESIST.POISON })
            return
        end
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect, resist = RESIST.POISON })
        if target then
            target:buff(sp, buff_time, me)
        end
    end,

    on_buff = function(me, sp)
        me:delirious(true)
    end,

    on_unbuff = function(me, sp)
        me:delirious(false)
    end,

    on_concast = function(me, caster, buff)
        local damage = math.min((me:maxhp() * 5) // 100, 14994)
        if damage > me:hp() - 100 then
            damage = math.max(0, me:hp() - 100)
        end
        if caster ~= nil then
            caster:damage_to(me, damage,
                { critical = false, rate = caster:skill_damage_rate() / 1000.0, physical = false })
        else
            me:damage(damage)
        end
    end
}
