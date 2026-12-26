-- spell: 장군의저주

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(50000, 60000),
            effect = 138,
            sound  = 8,
            delay  = 6,
        })
    end,
}
