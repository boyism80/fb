-- spell: 폭류유성
-- 폭류유성 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        local damage = math.floor(me:hp() * 0.75 + me:mp() * 1.5)
        local hp = nil
        local mp = math.max(30, me:mp() // 2)
        local sound = 500
        local effect = 161
        local delay = 420

        if not spell.damage_area(me, me:nears(OBJECT_TYPE.LIFE, 6, 5), sp, { damage = damage, hp = hp, mp = mp, sound = sound, effect = { me = effect } }) then
            return
        end

        local current = me:hp()
        me:hp_down(current - current // 2)
        if me:is(OBJECT_TYPE.CHARACTER) then
            me:spell(sp):delay(delay)
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
