-- spell: 천귀살상

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            action = 2,
            damage = math.random(200000, 280000),
            effect = 140,
            sound  = 8,
            delay  = 8,
        })
        sleep(1820)
    end,
}
