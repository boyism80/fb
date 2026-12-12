-- spell: 금강불체
-- 금강불체 캐스팅
local spell = require('lib.spell')

-- 금강불체 버프 효과

-- 금강불체 버프 해제 효과

return {
    on_cast = function(me, sp)
        local mp = 600
        local effect = 50
        local sound = 84
        local buff_time = 12

        local error = me:assert(STATE.GHOST, STATE.RIDING)
        if error ~= nil then
            return me:message(error)
        end

        if me:mp() < mp then
            spell.message_mp_lack(me)
            return false
        end
        me:mp_down(mp)

        local success = math.random() < 0.3
        if not debug() and not success then
            return me:message(text('SCRIPT_NPC_361_732FE33A'))
        end

        if spell.buff_cast(me, me, sp, { mp = 0, sound = sound, effect = effect }) then
            me:buff(sp, buff_time)
        end
    end,

    on_buff = function(me, sp)
        me:invincible(true)
    end,

    on_unbuff = function(me, sp)
        me:invincible(false)
    end,

    -- on_concast = function(me, sp)
    -- end
}
