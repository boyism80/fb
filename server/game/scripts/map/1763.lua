-- map: 길림성 (유두절 폭포 목욕)
-- Warp tiles: (183-185,5-6), (176-178,5-6) -> on_yudu_bath
local festival = require('lib.festival')

local ACHIEVEMENT_BATH = 560

local function push_back(me)
    local map = me:map()
    if map == nil then
        return
    end
    local x, y = me:position()
    me:message(text('SCRIPT_LIB_CHILSUNG_ENTRANCE_A3A3C1A6'), MESSAGE_TYPE.STATE)
    me:map(map, x, y + 1)
end

return {
    on_yudu_bath = function(me)
        if me == nil or not me:is(OBJECT_TYPE.CHARACTER) then
            return
        end
        if not festival.is('유두') then
            push_back(me)
            return
        end
        if me:isbuff('반짝반짝') then
            push_back(me)
            return
        end

        me:buff('반짝반짝', 185)
        me:message(text('SCRIPT_MAP_1763_D04610A5'), MESSAGE_TYPE.STATE)
        me:push_achievement(ACHIEVEMENT_BATH, text('SCRIPT_MAP_1763_767E6D1A'), 7, 1)
    end,
}
