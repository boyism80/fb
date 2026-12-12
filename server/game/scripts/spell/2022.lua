-- spell: 파천검무
-- 파천검무 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        local function failed(me)
            me:message(text('SCRIPT_SPELL_2022_10B5409B', sp:name()))
        end

        local sound = 501
        local effect = 167
        local hp = me:hp() // 2
        local mp = 0
        local damage = me:hp()
        local message = text('SCRIPT_SPELL_2022_A0401730')
        local delay = 30

        local map = me:map()
        if map == nil then
            return failed(me)
        end

        if not map:movable(me, 5) then
            return failed(me)
        end

        local nears = spell.nears_exclude_item(me)
        local x, y = me:position()
        local direction = me:direction()
        local targets = {}
        for i = 1, 4 do
            local obj = spell.front_obj(x, y, direction, i, nears, OBJECT_TYPE.LIFE)
            if obj ~= nil then
                table.insert(targets, obj)
            end
        end

        if #targets > 0 then
            if me:is(OBJECT_TYPE.CHARACTER) then
                local error = me:assert(STATE.GHOST, STATE.RIDING)
                if error ~= nil then
                    me:message(error)
                    return
                end
            end
            if me:mp() < mp then
                spell.message_mp_lack(me)
                return
            end

            me:position(me:front_position(5))
            spell.attack_cast(me, targets, sp, { hp = hp, mp = mp, damage = damage, message = message, sound = sound, effect = effect, delay = delay })
            return
        else
            return failed(me)
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
