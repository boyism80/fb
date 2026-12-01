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
                you:message(string.format('%s님이 %s 가합니다.', me:name(), name_with(sp:name(), '을', '를')))
            else
                you:message(string.format('%s %s 가합니다.', name_with(me:name(), '이', '가'), name_with(sp:name(), '을', '를')))
            end
        end
    end,
}
