-- spell: 나막신던지기

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(1500, 2000),
            effect = 127,
            sound  = 709,
            delay  = 4,
        })
    end,
}
