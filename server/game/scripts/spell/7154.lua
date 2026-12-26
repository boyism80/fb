-- spell: 적사안환

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(1300, 1700),
            effect = 146,
            sound  = 8,
            delay  = 4,
        })
    end,
}
