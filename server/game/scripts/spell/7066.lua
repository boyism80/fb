-- spell: 할퀴기

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(43000, 48000),
            effect = 31,
            sound  = 4,
            delay  = 4,
        })
    end,
}
