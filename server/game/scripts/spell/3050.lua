-- spell: 몬스터노도성황
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:concast('on_concast')
    end,

    on_cast = function(me, you, sp)
        local mp = 0
        local sound = 106
        local effect = 96
        local buff_time = 30
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect })
        if target then
            target:buff(sp, buff_time, me)
        end
    end,

    on_concast = function(me, caster, buff)
        local damage = (me:maxhp() * 2) // 100
        if caster ~= nil then
            caster:damage_to(me, damage,
                { critical = false, rate = caster:skill_damage_rate() / 1000.0, physical = false })
        else
            me:damage(damage)
        end
        me:effect(96)
    end
}
