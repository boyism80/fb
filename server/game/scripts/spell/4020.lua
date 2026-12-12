local spell = require('lib.spell')
-- spell: 환군마술
local function ride_target(caster, target, sp, buff_time, sound)
    local state = target:state()
    if state ~= STATE.NORMAL and state ~= STATE.CLOACK then
        return false
    end
    if target:isbuff(sp) then
        return false
    end

    target:sound(sound)
    target:ridable_id(1)
    target:state(STATE.RIDING)
    target:buff(sp, buff_time, caster)
    if caster ~= target then
        spell.message_learned_other(target, caster, sp)
    end
    return true
end

return {
    on_cast = function(me, sp)
        local mp = 300
        local sound = 196
        local buff_time = 600
        local delay = 600

        local err = me:assert(STATE.GHOST)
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
        spell.message_learned(me, sp)

        local applied = false
        local group = me:group()
        if group ~= nil then
            local map = me:map()
            for _, name in ipairs(group:members()) do
                local ch = name2ch(name, me)
                if ch ~= nil and map ~= nil and ch:map() == map then
                    if ride_target(me, ch, sp, buff_time, sound) then
                        applied = true
                    end
                end
            end
        end

        if applied and me:is(OBJECT_TYPE.CHARACTER) then
            me:spell(sp):delay(delay)
        end
    end,

    on_unbuff = function(me, sp)
        if me:state() == STATE.RIDING then
            me:state(STATE.NORMAL)
        end
    end,
}
