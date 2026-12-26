-- spell: 천황파

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(100000, 200000),
            effect = 123,
            sound  = 72,
            delay  = 8,
        })
    end,
}
