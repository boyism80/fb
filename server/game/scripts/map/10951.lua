-- map: 세시호수

local TILE_MIN = 10238
local TILE_MAX = 10240
local CARP_CHANCE = 0.1
local ITEM_NET_ID = 242

return {
    on_init = function(model)
        model:walk({ event = '칠석', tile = { TILE_MIN, TILE_MAX }, chance = CARP_CHANCE }, 'on_catch_carp')
    end,

    on_catch_carp = function(me)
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
