-- spell: 소환
-- 소환 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        if me:name() == name then
            me:message(text('SCRIPT_SPELL_4_D2C0AF67'))
            return
        end

        local map = me:map()
        if map == nil then
            me:message(text('SCRIPT_SPELL_4_D75A3C4D'))
            return
        end

        local x, y = me:position()
        local direction = me:direction()
        local ch = name2ch(name, me)
        if ch == nil then
            if map:instance() then
                me:message(text('SCRIPT_SPELL_4_D005BEB8'))
            elseif spell.reachable(me, name) and spell.cast(me, nil, nil, { mp = 30 }) then
                if me:summon(name) == true then
                    me:action(ACTION.CAST_SPELL, DURATION.SPELL)
                    me:sound(36)
                    me:effect(3)
                    spell.message_learned(me, sp)
                else
                    me:mp_up(30)
                    me:message(text('SCRIPT_SPELL_4_6810FD16'))
                end
            end
            return
        end
        if ch:role() > me:role() or (ch:role() == me:role() and ch:level() > me:level()) then
            me:message(text('MESSAGE_SPELL_DISABLED_AREA'))
            return
        end
        if not spell.teleportable(me, ch, map) then
            me:message(text('SCRIPT_SPELL_4_D005BEB8'))
            return
        end

        local sound = 36
        local effect = 3
        local mp = 30
        if spell.cast(me, nil, nil, { mp = mp }) then
            local new_x, new_y = spell.teleport_lookup(me, map, x, y, direction)
            if ch:map(map, new_x, new_y) == true then
                me:action(ACTION.CAST_SPELL, DURATION.SPELL)
                me:sound(sound)
                me:effect(effect)
                spell.message_learned(me, sp)
            else
                me:mp_up(mp)
                me:message(text('SCRIPT_SPELL_4_6810FD16'))
            end
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
