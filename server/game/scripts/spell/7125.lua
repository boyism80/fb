-- spell: 암흑파

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_front(me, sp, {
            shout  = text('SCRIPT_MOB_1033_9DAFC797', sp:name()),
            damage = math.random(200000, 300000),
            effect = 139,
            sound  = 8,
            delay  = 4,
        })
    end,
}
