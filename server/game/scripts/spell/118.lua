-- spell: 오성금강퇴
-- 오성금강퇴: deal damage to the target in front; consumes caster HP.
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        local front = me:front(OBJECT_TYPE.LIFE)
        if front == nil then
            me:message(text('SCRIPT_SPELL_113_97B7DA7B'))
            return
        end
        local hp_cost = 3840
        local damage = 3840
        if me:hp() < hp_cost then
            me:message(text('SCRIPT_SPELL_113_CD896AFB'))
            return
        end
        me:hp(me:hp() - hp_cost)
        spell.damage(me, front, sp, { damage = damage, mp = 0, sound = 8, effect = 32 })
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
