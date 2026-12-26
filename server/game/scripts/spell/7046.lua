-- spell: 천뇌주

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(40000, 50000),
            effect = 186,
            sound  = 8,
            delay  = 4,
        })
    end,
}
