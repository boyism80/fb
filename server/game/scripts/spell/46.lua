-- spell: 용의제팔주
-- 용의제팔주: debuff (curse), AC 65, 13s, effect 53, sound 40.
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        local mp = 40
        local sound = 40
        local effect = 53
        local buff_time = 13
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect })
        if target then
            target:buff(sp, buff_time, me)
        end
    end,

    on_buff = function(me, sp)
        me:buff_defense(me:buff_defense() + 65)
    end,

    on_unbuff = function(me, sp)
        me:buff_defense(me:buff_defense() - 65)
    end,

    -- on_concast = function(me, sp)
    -- end
}
