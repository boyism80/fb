-- spell: 옥화

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(103000, 103000),
            effect = 74,
            sound  = 8,
            delay  = 4,
        })
    end,
}
