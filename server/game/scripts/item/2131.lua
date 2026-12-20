-- item: 시력회복의귀걸이

return {
    -- on_wear = function(me, item)
    -- end,

    -- on_unwear = function(me, item)
    -- end,

    on_concast = function(me, item)
        if me:isbuff('절망') then
            me:unbuff('절망')
        end
    end,

    on_init = function(model)
        model:concast('on_concast')
    end
}
