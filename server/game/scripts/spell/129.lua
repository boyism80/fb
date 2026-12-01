-- spell: 소림강시둔갑술
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        local mobs = {
            ['흡혈강시'] = name2mob('흡혈강시'):look(),
            ['아기강시'] = name2mob('아기강시'):look(),
            ['흑발강시'] = name2mob('흑발강시'):look()
        }
        spell.disguise(me, mobs, name, sp, { mp = 30, sound = 25, effect = 3, buff_time = 60 })
    end,

    on_unbuff = function(me, sp)
        me:mimic(nil)
    end,
}
