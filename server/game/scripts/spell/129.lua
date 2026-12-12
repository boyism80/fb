-- spell: 소림강시둔갑술
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        local mobs = {
            ['흡혈강시'] = id2mob(538):look(),
            ['아기강시'] = id2mob(148):look(),
            ['흑발강시'] = id2mob(539):look()
        }
        spell.disguise(me, mobs, name, sp, { mp = 30, sound = 25, effect = 3, buff_time = 60 })
    end,

    on_unbuff = function(me, sp)
        me:mimic(nil)
    end,
}
