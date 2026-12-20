-- map: 오작교 (Magpie Bridge)
local magpie_bridge = require('lib.magpie_bridge')

return {
    on_init = function(model)
        model:walk({ event = '칠석', area = { { magpie_bridge.BRIDGE_X1, magpie_bridge.BRIDGE_Y, magpie_bridge.BRIDGE_X2, magpie_bridge.BRIDGE_Y } } }, 'on_bridge_step')
    end,

    on_bridge_step = magpie_bridge.on_step,
    on_map_enter = magpie_bridge.on_bridge_enter,
    on_map_leave = magpie_bridge.on_bridge_leave,
}
