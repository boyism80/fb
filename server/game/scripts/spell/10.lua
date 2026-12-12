-- spell: 사자후도적
-- 사자후도적 캐스팅

return {
    on_cast = function(me, spell, message)
        me:shout(message, '[{}]: {}', MESSAGE_TYPE.SHOUT, BROADCAST_TYPE.WORLD,
            { respect_roar = true, log = 'shout_spell' })
        me:message(text('MESSAGE_SPELL_CAST', spell:name()))
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
