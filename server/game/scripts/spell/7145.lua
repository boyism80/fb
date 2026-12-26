-- spell: 코가닌자'식

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_front(me, sp, {
            damage = math.random(100000, 150000),
            effect = 119,
            sound  = 90,
            delay  = 4,
        })
    end,
}
