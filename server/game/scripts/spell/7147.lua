-- spell: 백호검무'범

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_front(me, sp, {
            damage = math.random(5000, 7000),
            effect = 69,
            sound  = 90,
            delay  = 4,
        })
    end,
}
