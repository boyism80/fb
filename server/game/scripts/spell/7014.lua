-- spell: 독구름

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            action = 3,
            damage = math.random(4000, 5000),
            effect = 139,
            sound  = 8,
            delay  = 4,
        })
        sleep(1040)
    end,
}
