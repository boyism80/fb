-- spell: 뇌전화살

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(50000, 60000),
            effect = 95,
            sound  = 8,
            delay  = 4,
        })
    end,
}
