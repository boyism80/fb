-- spell: 시험숫자넷

return {
    on_cast = function(me, sp, numbers)
        me:message(sp:name() .. ': ' .. table.concat(numbers, ', '))
    end,
}
