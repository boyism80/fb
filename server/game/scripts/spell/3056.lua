-- spell: 마기지체
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:damaged('on_damaged')
    end,

    on_cast = function(me, sp)
        local mp = 160
        local sound = 105
        local effect = 111
        local buff_time = 60
        local delay = 180
        if spell.buff_cast(me, me, sp, { mp = mp, sound = sound, effect = effect }) then
            me:buff(sp, buff_time)
            if me:is(OBJECT_TYPE.CHARACTER) then
                me:spell(sp):delay(delay)
            end
        end
    end,

    on_unbuff = function(me, sp)
        if me:is(OBJECT_TYPE.CHARACTER) then
            local learned = me:spell(sp)
            if learned ~= nil then
                learned:delay(180)
            end
        end
    end,

    on_damaged = function(me, attacker, sp)
        if attacker == nil or attacker == me then
            return
        end
        if math.random(1, 100) >= 25 then
            return
        end
        if not spell.damageable_life(me, attacker) then
            return
        end
        if attacker:isbuff('호체주술') or attacker:isbuff('마기지체저주') then
            return
        end
        if spell.try_spell_reflect(me, attacker) then
            return
        end

        attacker:effect(108)
        attacker:sound(105)
        attacker:buff('마기지체저주', 30, me)
        if attacker:is(OBJECT_TYPE.CHARACTER) then
            attacker:message(text('MESSAGE_SPELL_INFLICT', me:name(), sp:name()))
        end
    end,
}
