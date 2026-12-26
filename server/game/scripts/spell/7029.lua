-- spell: 눈회오리

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(15000, 30000),
            effect = 173,
            sound  = 707,
            delay  = 4,
        })
    end,
}
