-- spell: 시험숫자하나

return {
    on_cast = function(me, sp, numbers)
        me:message(sp:name() .. ': ' .. table.concat(numbers, ', '))
    end,
}
