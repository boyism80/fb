-- spell: 몬스터중독
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:concast('on_concast')
    end,

    on_cast = function(me, you, sp)
        local mp = 0
        local sound = 68
        local effect = 14
        local buff_time = 30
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
