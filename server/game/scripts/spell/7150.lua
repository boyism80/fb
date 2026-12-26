-- spell: 백호검무'왕

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(5000, 10000),
            effect = 8,
            sound  = 73,
            delay  = 4,
        })
    end,
}
