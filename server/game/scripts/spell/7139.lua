-- spell: 흑운멸생

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_around(me, sp, {
            range  = 8,
            damage = math.random(1000000, 1100000),
            effect = 183,
            sound  = 8,
            delay  = 15,
        })
    end,
}
