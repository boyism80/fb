-- Shared helpers for 삼짇날 butterfly catching jars (채집통 [0..10 마리]).
local enum = require('lib.enum')

local JAR_NAMES = {}
for i = 0, 10 do
    JAR_NAMES[i] = string.format('채집통 [%d 마리]', i)
end

local MAP_DALMAJI = 10946
local NET_ITEM_ID = 246

local M = {}

M.JAR_NAMES = JAR_NAMES

function M.find_count(me)
    for i = 10, 0, -1 do
        if me:has_items(JAR_NAMES[i], 1) then
            return i
        end
    end
    return nil
end

function M.upgrade(me)
    local count = M.find_count(me)
    if count == nil then
        return false
    end
    if count >= 10 then
        me:message(text('SCRIPT_LIB_BUTTERFLY_JAR_04DE4682'))
        return false
    end

    local from_name = JAR_NAMES[count]
    local to_name = JAR_NAMES[count + 1]
    return me:exchange({ ['item'] = { [from_name] = 1 } }, { ['item'] = { [to_name] = 1 } }, { delete_type = ITEM_DELETE_TYPE.REDUCE }) == enum.exchange_result.OK
end

-- Called from butterfly mob on_mob_damaged (before the mob is removed on lethal hit).
function M.try_catch(attacker, mob)
    if attacker == nil or mob == nil then
        return false
    end
    if not attacker:is(OBJECT_TYPE.CHARACTER) then
        return false
    end

    local map = attacker:map()
    if map == nil or map:model():id() ~= MAP_DALMAJI then
        return false
    end

    local weapon = attacker:weapon()
    if weapon == nil or weapon:model():id() ~= NET_ITEM_ID then
        return false
    end

    if attacker:role() < ROLE.ADMIN then
        math.randomseed(seed())
        if math.random(1, 5) > 1 then
            attacker:message(text('SCRIPT_LIB_BUTTERFLY_JAR_43F8EB82'))
            return false
        end
    end

    return M.upgrade(attacker)
end

function M.shake(me, item)
    local has_butterflies = false
    for i = 1, 10 do
        if me:has_items(JAR_NAMES[i], 1) then
            has_butterflies = true
            break
        end
    end
    if not has_butterflies then
        return
    end

    local model = item ~= nil and item:model() or me
    local btn = me:dialog(model, text('SCRIPT_LIB_BUTTERFLY_JAR_8E25CCD3'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    for i = 1, 10 do
        if me:has_items(JAR_NAMES[i], 1) then
            me:rmitem(JAR_NAMES[i], 1, ITEM_DELETE_TYPE.REDUCE)
        end
    end
    if not me:has_items(JAR_NAMES[0], 1) then
        me:mkitem(JAR_NAMES[0], 1)
    end
end

return M
