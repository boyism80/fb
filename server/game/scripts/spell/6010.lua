-- spell: 멍석말이
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:concast('on_concast')
    end,

    on_cast = function(me, you, sp)
        local buff_time = 20
        spell.mob_debuff(me, you, sp, { time = buff_time, delay = 60, sound = 8, effect = 189, resist = RESIST.POISON })
    end,

    on_concast = function(me, caster, buff)
        local damage = spell.endured(me, (me:maxhp() * 27) // 1000)
        if damage > me:hp() - 100 then
            damage = math.max(0, me:hp() - 100)
        end
        me:damage(damage)
        me:effect(189)
    end
}
