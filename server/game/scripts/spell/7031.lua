-- spell: 염승천곤

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(7000, 8000) * 10,
            effect = 174,
            sound  = 8,
            delay  = 4,
        })
    end,
}
