-- spell: 맵번호
-- 맵번호 캐스팅

return {
    on_cast = function(me, spell, name)
        local map = name2map(name, { locale = locale() })
        if map == nil then
            me:message(text('SCRIPT_SPELL_5005_3E34A3E2'), MESSAGE_TYPE.POPUP)
        else
            me:message(tostring(map:model():id()), MESSAGE_TYPE.POPUP)
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
