-- map: 세시호수

local festival = require('lib.festival')

local TILE_MIN = 10238
local TILE_MAX = 10240
local ITEM_NET_ID = 242

return {
    on_map_move = function(me)
        if not festival.is('칠석') then
            return
        end

        local map = me:map()
        if map == nil then
            return
        end

        local x, y = me:position()
        local tile_id = map:tile(x, y)
        if tile_id == nil or tile_id < TILE_MIN or tile_id > TILE_MAX then
            return
        end

        if math.random(1, 10) ~= 1 then
            return
        end

        if me:has_items('잉어', 1) then
            return
        end

        local weapon = me:weapon()
        if weapon == nil or weapon:model():id() ~= ITEM_NET_ID then
            me:dialog(nil, text('SCRIPT_MAP_10951_2CBC6F5D'), { prev = false, next = false })
            return
        end

        if me:mkitem('잉어', 1) == nil then
            return
        end
        me:message(text('SCRIPT_MAP_10951_7B88043A'), MESSAGE_TYPE.STATE)
        me:dialog(nil, text('SCRIPT_MAP_10951_34605EE1'), { prev = false, next = false })
    end,
}
