-- spell: 암흑진

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            action = 2,
            damage = math.random(7000, 10000),
            effect = 143,
            sound  = 8,
            delay  = 4,
        })
        sleep(1040)
    end,
}
