-- spell: 낙뢰천

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(1800, 2200),
            effect = 143,
            sound  = 8,
            delay  = 4,
        })
    end,
}
