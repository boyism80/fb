-- npc: 추모NPC
local quest = require('lib.quest')
local enum = require('lib.enum')
local COOLDOWN_SEC = 600
local FLOWER_NAME = "추모국화"
local BALLOON_NAME = "추모풍선"
local BALLOON_CHANCE = 10

local function next_available(me)
    local q = me:quest(quest.QUEST_CHOOMO)
    if q == nil then
        return 0
    end
    local p = q:param()
    if p == nil or p == "" then
        return 0
    end
    return tonumber(p) or 0
end

local function set_cooldown(me)
    local now_ts = now()
    if not now_ts or now_ts <= 0 then
        return
    end
    local q = me:quest(quest.QUEST_CHOOMO)
    if q == nil then
        q = me:start_quest(quest.QUEST_CHOOMO)
        if q == nil then
            return
        end
    end
    if q then
        q:param(tostring(now_ts + COOLDOWN_SEC))
    end
end

return {
    on_click = function(me, npc)
        local sel, btn = me:list(npc, text('SCRIPT_NPC_553_E2C5D0A6'), { text('SCRIPT_NPC_553_83777364'), text('SCRIPT_NPC_553_240A648A') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            local d = me:dialog(npc, text('SCRIPT_NPC_553_3D4B70B4'), { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            d = me:dialog(npc, text('SCRIPT_NPC_553_17BA4614'), { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_553_7083280B'), { prev = false, next = false })
            return
        end
        if sel ~= 2 then
            return
        end

        local now_ts = now()
        local next_ts = next_available(me)
        if now_ts and now_ts > 0 and next_ts > now_ts then
            local tick = next_ts - now_ts
            me:dialog(npc, text('SCRIPT_NPC_553_B45777EF', tick), { prev = false, next = false })
            return
        end

        local reward = nil
        if math.random(1, 100) <= BALLOON_CHANCE then
            reward = { ['item'] = { [BALLOON_NAME] = 1 } }
        end
        local code = me:exchange({ ['item'] = { [FLOWER_NAME] = 1 } }, reward)
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_553_F98A951B'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_553_C920ECF3'), { prev = false, next = false })
            return
        end
        set_cooldown(me)
        broadcast(text('SCRIPT_NPC_553_5608456E', me:name()), MESSAGE_TYPE.WORLD, BROADCAST_TYPE.WORLD)
        if reward == nil then
            me:dialog(npc, text('SCRIPT_NPC_553_B5BF0C6C'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_553_04427C94'), { prev = false, next = false })
        end
    end
}
