-- spell: 공력주입
-- 공력주입 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        if not you:is(OBJECT_TYPE.LIFE) then
            return spell.message_no_effect(me)
        end

        local mp = me:mp()
        local sound = 80
        local effect = 18
        if spell.cast(me, you, sp, { mp = mp, sound = sound, effect = effect }) then
            you:mp(math.min(you:maxmp(), you:mp() + mp))
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
