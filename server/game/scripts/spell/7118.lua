-- spell: 망치휘두르기

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(103000, 148000),
            effect = 31,
            sound  = 4,
            delay  = 8,
        })
    end,
}
