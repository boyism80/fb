-- spell: 만파지독
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        local mp = 600
        local sound = 70
        local effect = 1
        local buff_time = 7
        local delay = 60
        local hits = spell.area_debuff_cast(me, sp, {
            mp = mp,
            sound = sound,
            effect = effect,
            width = 8,
            height = 7,
            resist = RESIST.PARALYSIS,
        })
        for _, you in ipairs(hits) do
            you:buff(sp, buff_time, me)
        end
        if #hits > 0 and me:is(OBJECT_TYPE.CHARACTER) then
            me:spell(sp):delay(delay)
        end
    end,

    on_buff = function(me, sp)
        me:paralysis(true)
    end,

    on_unbuff = function(me, sp)
        me:paralysis(false)
    end,
}
