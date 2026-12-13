-- spell: 청룡마령참
-- 청룡마령참 캐스팅

return {
    on_cast = function(me, you, spell)
        you:effect(0x89)
        you:sound(0x08)
        if you:is(OBJECT_TYPE.CHARACTER) then
            you:message(text('MESSAGE_SPELL_INFLICT', me:name(), spell:name()))
        end

        me:action(0x03)
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
