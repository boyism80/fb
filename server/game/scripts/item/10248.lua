-- item: 낡은봉투

local enum = require('lib.enum')

return {
    on_activated = function(me, item)
        local model = item:model()
        local selected = me:list(model, text('SCRIPT_ITEM_10248_D0331ABD'), { text('SCRIPT_ITEM_10248_8A249B34'), text('SCRIPT_ITEM_10248_FAF5FAF4') })
        if selected == nil then
            return
        end

        if selected == 1 then
            return
        end

        local code = me:exchange({ ['item'] = { ['낡은봉투'] = 1 } },
            { ['item'] = { ['낡은연애편지'] = 1 } }
        )
        if code ~= enum.exchange_result.OK then
            return
        end
        local added = me:item('낡은연애편지')
        me:active(added)
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
