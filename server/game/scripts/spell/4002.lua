-- spell: 공력증강
-- 공력증강 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        local mp = 30
        local effect = 11
        local sound = 65

        local error = me:assert(STATE.GHOST, STATE.RIDING)
        if error ~= nil then
            return me:message(error)
        end

        if me:mp() < mp then
            spell.message_mp_lack(me)
            return false
        end
        me:mp_down(mp)

        local percent = 0.5 + ((me:int() / 255) * 0.5)
        local success = spell.boolean_random(percent)
        if not success then
            return me:message(text('SCRIPT_SPELL_4002_CABC4721'))
        end

        me:mp(me:maxmp(), false)
        me:hp(math.max(100, me:hp() - math.floor(me:maxmp() * 0.4)), false)
        me:update()
        me:effect(effect)
        me:sound(sound)
        spell.message_learned(me, sp)
        me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
        return true
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
