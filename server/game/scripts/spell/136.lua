-- spell: 운랑둔갑술
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        local mobs = {
            ['운랑'] = name2mob('운랑'):look()
        }
        spell.disguise(me, mobs, name, sp, { mp = 30, sound = 25, effect = 3, buff_time = 60 })
    end,

    on_unbuff = function(me, sp)
        me:mimic(nil)
    end,
}
