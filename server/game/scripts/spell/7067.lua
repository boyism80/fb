-- spell: 용의포효

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(55000, 108000),
            effect = 93,
            sound  = 4,
            delay  = 4,
        })
    end,
}
