-- spell: 석광탄

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(8000, 10000),
            effect = 106,
            sound  = 8,
            delay  = 4,
        })
    end,
}
