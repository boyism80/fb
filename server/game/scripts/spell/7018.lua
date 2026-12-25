-- spell: 인어의포박

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            action = 3,
            damage = math.random(50000, 70000),
            effect = 141,
            sound  = 8,
            delay  = 6,
        })
        sleep(910)
    end,
}
