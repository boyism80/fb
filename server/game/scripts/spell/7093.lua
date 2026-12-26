-- spell: 비루수

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(164800, 164801),
            effect = 76,
            sound  = 8,
            delay  = 4,
        })
    end,
}
