-- spell: 용의제칠노
-- 용의제칠노: debuff (curse), AC 63, 12s, effect 53, sound 40.
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        local mp = 40
        local sound = 40
        local effect = 53
        local buff_time = 12
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect })
        if target then
            target:buff(sp, buff_time, me)
        end
    end,

    on_buff = function(me, sp)
        me:buff_defense(me:buff_defense() + 63)
    end,

    on_unbuff = function(me, sp)
        me:buff_defense(me:buff_defense() - 63)
    end,

    -- on_concast = function(me, sp)
    -- end
}
