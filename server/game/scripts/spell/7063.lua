-- spell: 물어뜯기

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(23000, 28000),
            effect = 31,
            sound  = 4,
            delay  = 4,
        })
    end,
}
