-- spell: 호체주술
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:concast('on_concast')
    end,

    on_cast = function(me, sp)
        local mp = 160
        local sound = 94
        local effect = 62
        local buff_time = 60
        if spell.buff_cast(me, me, sp, { mp = mp, sound = sound, effect = effect }) then
            me:buff(sp, buff_time)
        end
    end,

    on_unbuff = function(me, sp)
        if me:is(OBJECT_TYPE.CHARACTER) then
            local learned = me:spell(sp)
            if learned ~= nil then
                learned:delay(195)
            end
        end
    end,

    on_concast = function(me, sp)
        for _, name in ipairs(spell.curse_guard_names) do
            if name ~= '마기지체저주' and me:isbuff(name) then
                me:unbuff(name)
                return
            end
        end
    end,
}
