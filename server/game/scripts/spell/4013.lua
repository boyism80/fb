local spell = require('lib.spell')
-- spell: 환마술
return {
    on_cast = function(me, sp)
        local mp = 300
        local sound = 196
        local buff_time = 300
        local delay = 300

        local err = me:assert(STATE.GHOST, STATE.RIDING, STATE.DISGUISE)
        if err then
            me:message(err)
            return
        end

        if me:mp() < mp then
            spell.message_mp_lack(me)
            return
        end
        me:mp_down(mp)
        me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
        me:sound(25)
        me:sound(sound)
        spell.message_learned(me, sp)
        me:buff(sp, buff_time)
        me:ridable_id(1)
        me:state(STATE.RIDING)
        if me:is(OBJECT_TYPE.CHARACTER) then
            me:spell(sp):delay(delay)
        end
    end,

    on_unbuff = function(me, sp)
        if me:state() == STATE.RIDING then
            me:state(STATE.NORMAL)
        end
    end,
}
