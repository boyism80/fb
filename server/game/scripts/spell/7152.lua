-- spell: 천리격세

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(1300, 1700),
            effect = 147,
            sound  = 4,
            delay  = 4,
        })
    end,
}
