-- spell: 독랑각

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(116000, 140000),
            effect = 75,
            sound  = 8,
            delay  = 4,
        })
    end,
}
