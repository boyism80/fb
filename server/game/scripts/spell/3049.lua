-- spell: 노도성황
-- 노도성황 캐스팅
local spell = require('lib.spell')

-- 노도성황 버프 효과
-- 노도성황 버프 해제 효과
-- 노도성황 지속 효과

return {
    on_init = function(model)
        model:concast('on_concast')
    end,

    on_cast = function(me, you, sp)
        local mp = 30
        local sound = 106
        local effect = 96
        local buff_time = 30
        local delay = 255
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect })
        if target then
            target:buff(sp, buff_time, me)
            if me:is(OBJECT_TYPE.CHARACTER) then
                me:spell(sp):delay(delay)
            end
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    on_concast = function(me, caster, buff)
        local damage = (me:maxhp() * 2) // 100
        if caster ~= nil then
            caster:damage_to(me, damage,
                { critical = false, rate = caster:skill_damage_rate() / 1000.0, physical = false })
        else
            me:damage(damage)
        end
        me:effect(96)
    end
}
