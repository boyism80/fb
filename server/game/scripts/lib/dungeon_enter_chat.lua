local M = {}

local FOX_CAVE_FIRST_MAP_ID = 392
local TIGER_CAVE_FIRST_MAP_ID = 402
local MANTIS_CAVE_FIRST_MAP_ID = 412

local FOX_FLOOR2 = text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_3CAA2905')
local FOX_FLOOR3 = text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_E62230E6', id2mob(17):name(), id2mob(319):name())
local FOX_EXIT = {
    text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_E6C8C9E8'),
    text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_E9A0EF4B'),
    text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_52D5CF86', id2mob(319):name()),
    text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_DB599B09'),
    text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_BD930893'),
}
local FOX_GHOST = text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_26607E11', id2npc(444):name())

local TIGER_FLOOR1 = text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_9E4F1780')
local TIGER_FLOOR2 = text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_B0E5B914')
local TIGER_FLOOR3 = text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_11020912', id2mob(613):name())

local MANTIS_1 = text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_1549ED50')
local MANTIS_2 = text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_58FA4685')
local MANTIS_3 = text('SCRIPT_LIB_DUNGEON_ENTER_CHAT_825DCBE0')

function M.on_enter(me)
    if me == nil or not me:is(OBJECT_TYPE.CHARACTER) then
        return
    end
    local map = me:map()
    if map == nil then
        return
    end

    local map_id = map:model():id()
    if map_id < TIGER_CAVE_FIRST_MAP_ID then
        local r = (map_id - FOX_CAVE_FIRST_MAP_ID + 1) % 3
        if r == 2 then
            me:chat(FOX_FLOOR2)
        elseif r == 0 then
            me:chat(FOX_FLOOR3)
        elseif me:state() == STATE.GHOST then
            me:chat(FOX_GHOST)
        else
            me:chat(FOX_EXIT[math.random(#FOX_EXIT)])
        end
    elseif map_id < MANTIS_CAVE_FIRST_MAP_ID then
        local r = (map_id - TIGER_CAVE_FIRST_MAP_ID + 1) % 3
        if me:state() == STATE.GHOST and r == 1 then
            me:chat(FOX_GHOST)
        elseif r == 1 then
            me:chat(TIGER_FLOOR1)
        elseif r == 2 then
            me:chat(TIGER_FLOOR2)
        else
            me:chat(TIGER_FLOOR3)
        end
    else
        local r = (map_id - MANTIS_CAVE_FIRST_MAP_ID + 1) % 3
        if r == 1 then
            me:chat(MANTIS_1)
        elseif r == 2 then
            me:chat(MANTIS_2)
        else
            me:chat(MANTIS_3)
        end
    end
end

return M
