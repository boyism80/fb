-- mob: 현랑귀랑

return {
    on_mob_attack = function(me, you)
        if math.random(5) ~= 1 then
            return
        end
        me:chat(text('SCRIPT_MOB_1119_EDAD8AC6'))
    end,
}
