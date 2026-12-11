-- spell: 용의제삼노
-- 용의제삼노: debuff (curse), AC 57, 6s, effect 53, sound 40.
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        local mp = 40
        local sound = 40
        local effect = 53
        local buff_time = 6
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect })
        if target then
            target:buff(sp, buff_time, me)
        end
    end,

    on_buff = function(me, sp)
        me:buff_defense(me:buff_defense() + 57)
    end,

    on_unbuff = function(me, sp)
        me:buff_defense(me:buff_defense() - 57)
    end,

    -- on_concast = function(me, sp)
    -- end
}
