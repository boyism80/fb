-- item: 고용상인계약서
local hired_merchant = require('lib.hired_merchant')

return {
    on_activated = function(me, item)
        hired_merchant.use_contract(me, item)
    end,
}
