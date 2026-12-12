-- item: 소환비서

return {
    on_activated = function(me, item)
        local front = me:front(OBJECT_TYPE.CHARACTER)
        if front == nil or front:level() >= me:level() then
            me:message(text('SCRIPT_ITEM_4001_9582CB9A'))
            return
        end

        if not me:rmitem(item, 1, ITEM_DELETE_TYPE.REDUCE) then
            return
        end
        local x, y = me:position()
        front:position(x, y)
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
