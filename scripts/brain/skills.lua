local protocol = require("integration.protocol")
local resp     = require("integration.response")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local ledger   = require("brain.ledger")
local trace    = require("brain.trace")
local dialog   = require("brain.policies.dialog")
local travel   = require("brain.policies.travel")
local wait     = require("brain.policies.wait")

local M = {}

local EMPTY_SLOT = 0xFF
local WEAR_WAIT  = 3000

local function synced(bot)
    wait.reply(bot, resp.internal_info, protocol.self_info(), function() return true end, WEAR_WAIT)
end

local function carried(brain, bot)
    local total = 0
    for _, item in ipairs(brain:inventory(bot)) do
        total = total + item.count
    end
    return total
end

local function settled(brain, bot, expect)
    local seen = brain:observe(bot)
    for key, value in pairs(expect or {}) do
        if seen[key] ~= value then
            return false, "UNCHANGED"
        end
    end
    return true
end

local SKILLS = {
    [ACTION.MOVE]   = function(brain, bot, action)
        local arrived, event = travel.go(brain, bot, action.dest)
        if arrived == false and action.dest.mob ~= nil and event ~= nil and (event.type == "BLOCKED" or event.type == "NO_ROUTE" or travel.barred(brain, bot, event)) then
            local visible = {}
            for _, mob in ipairs(brain:mobs(bot)) do
                visible[tostring(mob.oid)] = mob
            end
            brain:remember(bot, "unreachable", battle.unreached(brain:recall(bot, "unreachable"), action.dest.mob,
                bot:map(), brain:observe(bot).now, visible))
        end
        return arrived or travel.yielded(event), event and event.type
    end,
    [ACTION.ATTACK] = function(brain, bot, action)
        local event = battle.step(brain, bot, action.oid, action)
        if event.type == "KILLED" then
            log("debug", string.format("[brain:kill] bot=%s key=%s", bot:name(), tostring(action.key)))
        end
        return event.type == "KILLED" or event.type == "UNREACHABLE" or event.type == "OCCUPIED" or battle.going(event.type), event.type
    end,
    [ACTION.TALK]   = function(brain, bot, action)
        local npc = action.npc ~= nil and brain:npc(bot, action.npc) or nil
        if action.npc ~= nil and npc == nil then
            return false, "NO_NPC"
        end
        local opening = npc ~= nil and protocol.click(npc.oid) or nil
        local talked  = brain:talk(bot, opening, action.answers or {})
        if talked ~= "DONE" and talked ~= "UNANSWERED" then
            return false, talked
        end
        if action.spell ~= nil then
            synced(bot)
            if bot:spell_slot(action.spell) == EMPTY_SLOT then
                local untaught = brain:recall(bot, "untaught") or {}
                untaught[action.spell] = true
                brain:remember(bot, "untaught", untaught)
                return false, "UNCHANGED"
            end
        end
        return settled(brain, bot, action.expect)
    end,
    [ACTION.READ]   = function(brain, bot, action)
        local slot = bot:item_slot(action.item)
        if slot == EMPTY_SLOT then
            return false, "NO_ITEM"
        end
        local talked = brain:talk(bot, protocol.item_active(slot), action.answers or {})
        if talked ~= "DONE" and talked ~= "UNANSWERED" then
            return false, talked
        end
        return settled(brain, bot, action.expect)
    end,
    [ACTION.USE]    = function(brain, bot, action)
        for _ = 1, action.count or 1 do
            if brain:active(bot) == false or dialog.consume(bot, action.item) == false then
                return false, "NO_ITEM"
            end
        end
        return true
    end,
    [ACTION.PICK]   = function(brain, bot, action)
        local money  = bot:money()
        local before = carried(brain, bot)
        -- One pick takes every item under me (the server's loot with boost), so the picks end with the first that
        -- takes nothing: picked once for each item of the pile, a 진선 raised with 50 hp stood 4.1s on its pile of
        -- gear before its first heal and was struck down 6.5s after its raise (online 20261128-211139,
        -- 21:18:10.9-17.4; user 11-29: the pick on the corpse is very short).
        for _ = 1, #(action.oids or { 0 }) do
            if brain:active(bot) == false then
                return false, "INTERRUPTED"
            end
            if brain:loot(bot) == false then
                break
            end
        end
        if bot:money() == money and carried(brain, bot) == before then
            local stuck = {}
            for _, oid in ipairs(action.oids or {}) do
                stuck[tostring(oid)] = true
            end
            local known = brain:recall(bot, "stuck") or {}
            for _, item in ipairs(brain:items(bot)) do
                if known[tostring(item.oid)] then
                    stuck[tostring(item.oid)] = true
                end
            end
            brain:remember(bot, "stuck", stuck)
            trace.pick(brain, bot, action)
            return false, "UNCHANGED"
        end
        return true
    end,
    [ACTION.FORGET] = function(brain, bot, action)
        if action.key ~= nil then
            brain:remember(bot, action.key, nil)
        else
            brain:bury(bot, action.task)
        end
        return true
    end,
    [ACTION.EQUIP]  = function(brain, bot, action)
        local slot  = bot:item_slot(action.item)
        local count = bot:item_count(action.item)
        if slot == EMPTY_SLOT then
            return false, "NO_ITEM"
        end
        local worn = wait.reply(bot, resp.message, protocol.item_active(slot), function(packet)
            return packet.type == "STATE"
        end, WEAR_WAIT)
        synced(bot)
        -- The server lets no ghost wear anything (items::active), and that is no word on the piece: told as one, a
        -- 검성 that fell as its armour went back on never wore it again that run (online 20261130, seen by the user).
        if brain:observe(bot).ghost == true then
            return false, "GHOST"
        end
        if worn == nil or bot:item_count(action.item) >= count then
            local refused = brain:recall(bot, "refused") or {}
            refused[action.item] = bot:level()
            brain:remember(bot, "refused", refused)
            return false, "REFUSED"
        end
        return true
    end,
    [ACTION.CAST]   = function(brain, bot, action)
        battle.cool(brain, bot)
        if brain:active(bot) == false then
            return false, "INTERRUPTED"
        end
        local hp, mp = bot:hp(), bot:mp()
        if action.face ~= nil then
            brain:face(bot, action.face.x, action.face.y)
        end
        if brain:cast(bot, action.slot, action.oid, action.x, action.y) == false then
            return false, "NO_SPELL"
        end
        synced(bot)
        if action.roll ~= nil then
            -- A spell on a die roll (금강불체) is cast once its mana is spent, whether it took: a miss is a try counted
            -- in its odds (combat.rolled), not a failure to wait out, or the next try is held back while blows land.
            local hit = false
            for _, name in ipairs(brain:observe(bot).buffs or {}) do
                hit = hit or name == action.roll
            end
            if hit == false and bot:mp() == mp then
                return false, "UNCHANGED"
            end
            brain:remember(bot, "rolls", combat.tallied(brain:recall(bot, "rolls"), action.roll, hit))
            return true
        elseif action.buff ~= nil then
            for _, name in ipairs(brain:observe(bot).buffs or {}) do
                if name == action.buff then
                    return true
                end
            end
            return false, "UNCHANGED"
        elseif bot:hp() == hp and bot:mp() == mp then
            return false, "UNCHANGED"
        end
        return true
    end,
    -- The server's group command toggles: sent for one already in my group it takes that one out (internal
    -- /group/toggle). The group is read first and a member already in it is left alone: sent again, the invite
    -- that had made a group of poet94 and warrior93 took the warrior out three seconds later, twice (online 184910).
    -- Only an answer from the server refuses: with none in time the group may have been made all the same, and a
    -- refusal held for good on the map left the poet unable to ask again there.
    [ACTION.INVITE] = function(brain, bot, action)
        synced(bot)
        if string.find(brain:observe(bot).group or "", action.name, 1, true) ~= nil then
            return true
        end
        local answer = wait.reply(bot, resp.message, protocol.group(action.name), function(packet)
            return packet.text ~= nil and string.find(packet.text, action.name, 1, true) ~= nil
        end, WEAR_WAIT)
        synced(bot)
        local text = brain:observe(bot).group or ""
        log("debug", string.format("[brain:invite] bot=%s name=%s answered=%s grouped=%s", bot:name(), action.name,
            tostring(answer ~= nil), tostring(string.find(text, action.name, 1, true) ~= nil)))
        if string.find(text, action.name, 1, true) ~= nil then
            return true
        end
        return false, answer ~= nil and "REFUSED" or "UNANSWERED"
    end,
    [ACTION.LEAVE]  = function(brain, bot, action)
        wait.reply(bot, resp.message, protocol.group(bot:name()), function(packet)
            return packet.text ~= nil
        end, WEAR_WAIT)
        synced(bot)
        local text = brain:observe(bot).group or ""
        for _, name in ipairs(action.names or {}) do
            if string.find(text, name, 1, true) ~= nil then
                return false, "REFUSED"
            end
        end
        brain:remember(bot, "left", { names = action.names, at = brain:observe(bot).now, waited = action.waited })
        return true
    end,
    [ACTION.SAY]    = function(brain, bot, action)
        local held = action.gain ~= nil and bot:item_count(action.gain) or 0
        local sold = action.lose ~= nil and bot:item_count(action.lose) or 0
        bot:chat(action.text)
        synced(bot)
        if action.gain ~= nil and bot:item_count(action.gain) <= held then
            return false, "UNCHANGED"
        elseif action.lose ~= nil and bot:item_count(action.lose) >= sold then
            return false, "UNCHANGED"
        end
        return settled(brain, bot, action.expect)
    end,
}

function M.run(brain, bot, action)
    local skill = SKILLS[action.kind]
    if skill == nil then
        return false, "UNKNOWN_ACTION"
    end
    if action.forget then
        brain:bury(bot, "RECOVER")
    end
    if action.occupy ~= nil then
        brain:occupy(bot, action.occupy.map, action.occupy.load)
    end
    local mp           = bot:mp()
    local started      = action.arm ~= nil and brain:observe(bot).now or nil
    local done, reason = skill(brain, bot, action)
    trace.act(brain, bot, action, done, reason)
    ledger.act(brain, bot, action, done, mp)
    -- With other mobs beside me the walk off is made though the strike ended its mob (always): left out, a 검성 that
    -- ended one of two 흉노 beside it stood on, and the step it then chose came 19ms after the other's act (offline
    -- floor-entry scene, profile w4pp seed 6, 53.3-53.6s).
    if done and action.after ~= nil and (reason ~= "KILLED" or action.after.always == true) and brain:active(bot) then
        local alive = action.after.always == true
        for _, mob in ipairs(brain:mobs(bot)) do
            alive = alive or mob.oid == action.after.oid
        end
        pcall(function()
            local seen = {}
            for _, mob in ipairs(brain:mobs(bot)) do
                if mob.x ~= nil then
                    table.insert(seen, tostring(mob.oid) .. "@" .. tostring(mob.x) .. "," .. tostring(mob.y))
                end
            end
            local from = bot:position()
            log("debug",
                "[brain:kite] bot=" ..
                bot:name() ..
                " step from=" ..
                tostring(from[1]) ..
                "," ..
                tostring(from[2]) ..
                " to=" ..
                tostring(action.after.dest.x) ..
                "," ..
                tostring(action.after.dest.y) ..
                " mob=" ..
                tostring(action.after.oid) ..
                " expect=" .. table.concat(action.after.expect or {}, ",") .. " covers=[" .. tostring(action.after.covers) .. "] mobs=" .. table.concat(seen, " "))
        end)
        if alive and travel.go(brain, bot, action.after.dest) then
            brain:remember(bot, "kite", {
                map = bot:map(),
                oid = action.after.oid,
                expect = action.after.expect,
                at = brain:observe(bot).now,
                speed = action.after.speed,
            })
        end
    end
    if done and action.arm ~= nil and reason == "WAITED" and brain:active(bot) then
        pcall(function()
            local seen = {}
            for _, mob in ipairs(brain:mobs(bot)) do
                if mob.x ~= nil then
                    table.insert(seen, tostring(mob.oid) .. "@" .. tostring(mob.x) .. "," .. tostring(mob.y))
                end
            end
            local here = bot:position()
            log("debug",
                "[brain:kite] bot=" ..
                bot:name() ..
                " waited out at=" ..
                tostring(here[1]) ..
                "," ..
                tostring(here[2]) ..
                " mob=" ..
                tostring(action.arm.oid) ..
                " expect=" .. table.concat(action.arm.expect or {}, ",") .. " covers=[" .. tostring(action.arm.covers) .. "] mobs=" .. table.concat(seen, " "))
        end)
        brain:remember(bot, "kite", {
            map = bot:map(),
            oid = action.arm.oid,
            expect = action.arm.expect,
            at = started,
            speed = action.arm.speed,
        })
    elseif done and action.clear ~= nil and reason ~= "WAITED" and brain:active(bot) then
        brain:remember(bot, action.clear, nil)
    end
    if done and action.kind == ACTION.CAST and brain:active(bot) then
        local seen = brain:observe(bot)
        for _, learned in ipairs(seen.spells or {}) do
            if learned.slot == action.slot then
                brain:remember(bot, "cooled", combat.cooled(brain:recall(bot, "cooled"), learned.name, seen.now))
            end
        end
    end
    if done and reason == "KILLED" and action.tally ~= nil and brain:active(bot) then
        local record = brain:recall(bot, action.tally)
        if record ~= nil then
            record.killed = (record.killed or 0) + 1
            if record.killed >= (record.count or 1) then
                brain:remember(bot, action.tally, nil)
            else
                brain:remember(bot, action.tally, record)
            end
        end
    end
    return done, reason
end

return M
