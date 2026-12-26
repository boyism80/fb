-- spell: 환각의안개

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_around(me, sp, {
            range  = 16,
            shout  = text('SCRIPT_MOB_1033_9DAFC797', sp:name()),
            damage = math.random(400000, 450000),
            effect = 184,
            sound  = 8,
            delay  = 8,
        })
    end,
}
