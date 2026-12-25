-- spell: 소림강시둔갑술
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        local mobs = {
            id2mob(538),
            id2mob(148),
            id2mob(539)
        }
        spell.disguise(me, mobs, name, sp, { mp = 30, sound = 25, effect = 3, buff_time = 60 })
    end,

    on_unbuff = function(me, sp)
        me:mimic(nil)
    end,
}
