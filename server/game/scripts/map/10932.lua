-- map: 세시마을
local festival = require('lib.festival')
local chilsung = require('lib.chilsung_entrance')

-- Well tiles near 단오집 (머리감기 warp).
local WELL = {
    { 38, 3, 38, 6 },
    { 39, 3, 39, 3 },
    { 39, 6, 39, 7 },
    { 40, 2, 42, 2 },
    { 40, 7, 40, 7 },
    { 42, 7, 42, 7 },
    { 43, 3, 43, 3 },
    { 43, 6, 43, 6 },
}

return {
    on_init = function(model)
        model:walk({ event = '단오', area = WELL }, 'on_wash_hair')
    end,

    -- Warp dest script for 칠성당 entrance tiles (59,42)/(60,42).
    on_enter_chilsungdang = chilsung.try_enter,

    on_wash_hair = festival.wash_hair,
}
