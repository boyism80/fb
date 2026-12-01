-- spell: 마기지체저주

return {
    on_buff = function(me, sp)
        me:buff_phydef(me:buff_phydef() + 50)
    end,

    on_unbuff = function(me, sp)
        me:buff_phydef(me:buff_phydef() - 50)
    end,
}
