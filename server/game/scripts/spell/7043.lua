-- spell: 용의분노

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(5000, 10000),
            effect = 55,
            sound  = 72,
            delay  = 4,
        })
    end,
}
