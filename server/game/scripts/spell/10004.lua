-- spell: 월해협격
-- 월해협격 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        if not spell.assert_map_damage(me, you) then
            return
        end

        local result = spell.magic_hit(me, you, math.random(30000, 35000), {
            rate = me:skill_damage_rate() / 1000.0,
            effect = 120,
            sound = 8
        })
        if result == spell.magic_hit_result.HIT then
            if you:is(OBJECT_TYPE.CHARACTER) then
                spell.message_applied(you, me, sp)
            else
                you:message(text('SCRIPT_SPELL_10004_C305FF1A', me:name(), sp:name()))
            end
        end
    end,
}
