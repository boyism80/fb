-- spell: 수마파

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            action = 2,
            damage = math.random(30000, 40000),
            effect = 142,
            sound  = 8,
            delay  = 5,
        })
        sleep(1820)
    end,
}
