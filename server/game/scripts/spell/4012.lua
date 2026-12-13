-- spell: 무력화
-- 무력화 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        local mp = 500
        local sound = 85
        local effect = 10
        local error = me:assert(STATE.GHOST, STATE.RIDING)
        if error ~= nil then
            return me:message(error)
        end

        if me:mp() < mp then
            return spell.message_mp_lack(me)
        end
        me:mp_down(mp)

        local percent = 0.5 + ((me:int() / 255) * 0.5)
        local success = spell.boolean_random(percent)
        if not success then
            return me:message(text('MESSAGE_SPELL_FAILED', sp:name()))
        end

        you:effect(effect)
        you:sound(sound)
        spell.message_learned(me, sp)
        me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
        if me ~= you and you:is(OBJECT_TYPE.CHARACTER) then
            spell.message_learned_other(you, me, sp)
        end
        for _, buff in pairs(you:buffs()) do
            you:unbuff(buff)
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
