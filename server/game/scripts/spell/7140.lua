-- spell: 요정공격

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_front(me, sp, {
            damage = math.random(60000, 130000),
            effect = 91,
            sound  = 8,
            delay  = 4,
        })
    end,
}
