-- spell: 아공간베기

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_around(me, sp, {
            range  = 10,
            shout  = text('SCRIPT_MOB_1033_9DAFC797', sp:name()),
            damage = math.random(250000, 300000),
            effect = 121,
            sound  = 5,
            delay  = 8,
        })
    end,
}
