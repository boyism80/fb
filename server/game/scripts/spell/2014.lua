-- spell: 기문방술
-- 기문방술 캐스팅
local spell = require('lib.spell')

local function cloak_target(caster, target, sp, buff_time, sound, effect)
    if target:state() ~= STATE.NORMAL then
        return false
    end
    if target:isbuff('타척보') then
        caster:message('투명이 봉인되어 있습니다.')
        return false
    end
    if target:isbuff(sp) then
        return false
    end

    target:effect(effect)
    target:sound(sound)
    target:state(STATE.CLOACK)
    target:buff(sp, buff_time, caster)
    if caster ~= target then
        target:message(string.format('%s님이 %s 외워주셨습니다.', caster:name(), name_with(sp:name())))
    end
    return true
end

return {
    on_cast = function(me, sp)
        local mp = 600
        local sound = 60
        local effect = 90
        local buff_time = 30
        local delay = 120

        if me:state() ~= STATE.NORMAL then
            me:message('투명인 상태에서는 사용하실 수 없습니다.')
            return
        end

        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return
        end

        if me:mp() < mp then
            me:message('마력이 부족합니다.')
            return
        end
        me:mp_down(mp)
        me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
        me:message(string.format('%s 외웠습니다.', name_with(sp:name())))

        local applied = cloak_target(me, me, sp, buff_time, sound, effect)
        local group = me:group()
        if group ~= nil then
            local map = me:map()
            for _, name in ipairs(group:members()) do
                local ch = name2ch(name, me)
                if ch ~= nil and ch ~= me and map ~= nil and ch:map() == map then
                    if cloak_target(me, ch, sp, buff_time, sound, effect) then
                        applied = true
                    end
                end
            end
        end

        if applied and me:is(OBJECT_TYPE.CHARACTER) then
            me:spell(sp):delay(delay)
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    on_unbuff = function(me, sp)
        spell.uncloak(me)
    end,

    -- on_concast = function(me, sp)
    -- end
}
