-- spell: 괴력선참

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            action = 2,
            damage = math.random(100000, 280000),
            effect = 150,
            sound  = 8,
            delay  = 8,
        })
        sleep(1560)
    end,
}
