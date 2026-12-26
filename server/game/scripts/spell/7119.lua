-- spell: 암흑룡파

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(255000, 508000),
            effect = 93,
            sound  = 4,
            delay  = 8,
        })
    end,
}
