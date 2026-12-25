-- map: 고구려-일본배갑판
local whale_event = require('lib.whale_event')

return {
    on_map_init = whale_event.start,
    on_map_enter = whale_event.enter,
    on_map_leave = whale_event.leave,
}
