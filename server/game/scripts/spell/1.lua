-- spell: 비영사천문
-- 비영사천문 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, message)
        local map = me:map()
        if map == nil then
            return
        end

        local error = me:assert(STATE.GHOST, STATE.RIDING)
        if error ~= nil then
            me:message(error)
            return
        end

        local answer = string.lower(message or '')
        local input = nil
        if answer == '동' or answer == 'east' or answer == '1' then
            input = CARDINAL_DIRECTION.EAST
        elseif answer == '서' or answer == 'west' or answer == '2' then
            input = CARDINAL_DIRECTION.WEST
        elseif answer == '남' or answer == 'south' or answer == '3' then
            input = CARDINAL_DIRECTION.SOUTH
        elseif answer == '북' or answer == 'north' or answer == '4' then
            input = CARDINAL_DIRECTION.NORTH
        else
            return
        end

        local root = map:model():root()
        local cardinal = nil
        if root ~= nil then
            cardinal = root:cardinal(input)
        end
        if cardinal == nil then
            me:message(text('SCRIPT_SPELL_1_7111D7DE'))
            return
        end

        local dest, left, top, right, bottom = table.unpack(cardinal)
        math.randomseed(seed())
        local x = math.random(left, right)
        local y = math.random(top, bottom)

        -- Preserve instance slot across cardinal warps. dest:name() alone
        -- resolves to the source map and drops the caller's instance.
        local target = dest
        if map:instance() then
            target = dest:instance(map:slot())
        end
        if target == nil then
            me:message(text('SCRIPT_SPELL_1_7111D7DE'))
            return
        end

        local mp = 30
        local effect = nil
        local sound = 1
        if not spell.cast(me, me, sp, { mp = mp, sound = sound, effect = effect }) then
            return
        end

        if me:map(target, x, y) ~= true then
            me:mp_up(mp)
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
