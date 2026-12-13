-- item: 낡은금고

local enum = require('lib.enum')

return {
    on_activated = function(me, item)
        local model = item:model()
        if me:item('무쇠망치') == nil then
            me:dialog(model, text('SCRIPT_ITEM_20097_2E48B60D', id2item(20116):name()))
            return
        end

        local code = me:exchange({ ['item'] = { ['낡은금고'] = 1, ['무쇠망치'] = 1 } },
            { ['item'] = { ['낡은봉투'] = 1 } }
        )
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(model, text('SCRIPT_ITEM_1_3CB4E680'))
            return
        end
        me:dialog(model, text('SCRIPT_ITEM_20097_E907EF2E', id2item(20116):name()))
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
