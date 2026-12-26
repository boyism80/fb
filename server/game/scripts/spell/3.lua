-- spell: 출두
-- 출두 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        if me:name() == name then
            return me:message(text('SCRIPT_SPELL_3_7E2F3FC8'))
        end
        local ch = name2ch(name, me)
        if ch == nil then
            if spell.reachable(me, name) and spell.cast(me, nil, nil, { mp = 30, default_action = false }) then
                if me:follow(name) ~= true then
                    me:mp_up(30)
                    me:message(text('SCRIPT_SPELL_3_60277390'))
                end
            end
            return
        end
        if ch:role() > me:role() or (ch:role() == me:role() and ch:level() > me:level()) then
            return me:message(text('MESSAGE_SPELL_DISABLED_AREA'))
        end

        local map = ch:map()
        if map == nil then
            return me:message(text('SCRIPT_ITEM_10529_5BD208AB'))
        end
        if not spell.teleportable(me, me, map) then
            return me:message(text('SCRIPT_SPELL_3_AA9A6067'))
        end

        local sound = 29
        local effect = 16
        local mp = 30
        if spell.cast(me, nil, nil, { mp = mp, default_action = false }) then
            local x, y = ch:position()
            local direction = me:direction()
            local new_x, new_y, direction = spell.teleport_lookup(me, map, x, y, direction)
            local moved = me:map(map, new_x, new_y, {
                after = {
                    script = 'scripts/spell/3.lua',
                    func = 'on_arrive',
                    args = { sp:name(), direction, sound, effect },
                },
            })
            if moved ~= true then
                me:mp_up(mp)
                me:message(text('SCRIPT_SPELL_3_60277390'))
            end
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end,

    on_arrive = function(me, sp, direction, sound, effect)
        me:direction(direction)
        me:sound(sound)
        me:effect(effect)
        me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
        spell.message_learned(me, sp)
    end
}
