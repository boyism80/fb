-- spell: 광염일격

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(1300, 1700),
            effect = 112,
            sound  = 8,
            delay  = 4,
        })
    end,
}
