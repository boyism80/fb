-- spell: 시험물건

return {
    on_cast = function(me, sp, item)
        me:message(sp:name() .. ': ' .. item:name())
    end,
}
