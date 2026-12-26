-- spell: 거륵주독
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:concast('on_concast')
    end,

    on_cast = function(me, you, sp)
        local buff_time = 10
        spell.mob_debuff(me, you, sp, { time = buff_time, delay = 60, resist = RESIST.POISON })
    end,

    on_concast = function(me, caster, buff)
        local damage = spell.endured(me, (me:maxhp() * 24) // 1000)
        if damage > me:hp() - 1 then
            damage = math.max(0, me:hp() - 1)
        end
        me:damage(damage)
        me:effect(84)
    end
}
