local buyers   = require("brain.data.buyers")
local data     = require("brain.data.combat")
local job      = require("brain.data.job")
local teleport = require("brain.data.teleport")
local learning = require("brain.data.learning")
local outfits  = require("brain.data.outfits")
local shops    = require("brain.data.shops")
local combat   = require("brain.policies.combat")
local failure  = require("brain.policies.failure")
local ground   = require("brain.policies.ground")
local party    = require("brain.policies.party")
local lessons  = require("brain.policies.lessons")
local memo     = require("brain.policies.memo")
local near     = require("brain.policies.near")
local rest     = require("brain.tasks.rest")
local score    = require("brain.policies.score")
local value    = require("brain.policies.value")

local M = {}

local LEARN_MENU = 2

local plans   = setmetatable({}, { __mode = "k" })
local taughts = {}

local function stocked(snap, query, missing)
    local kinds = 0
    for name in pairs(missing.bought) do
        local source = shops[name] or outfits[name]
        if #query.npcs(source.npcs) == 0 then
            return false
        end
        kinds = kinds + 1
    end
    return kinds <= (snap.bag.capacity or 0) - (snap.bag.used or #snap.bag.items)
end

local function affordable(snap, query, entry)
    local missing = lessons.missing(snap, entry)
    return entry.level <= snap.self.level and missing.drops == 0 and
        (snap.self.money or 0) >= entry.money + missing.price and stocked(snap, query, missing), missing
end

local function unknown(snap)
    local known = {}
    for _, learned in ipairs(snap.spells or {}) do
        known[learned.name] = true
    end
    for name in pairs(snap.record.memory.untaught or {}) do
        known[name] = true
    end
    return known
end

local function standing(snap, query)
    local rate = 0
    for _, entry in ipairs(ground.standing(snap, query)) do
        if ground.reachable(snap, query, entry.candidate) then
            rate = math.max(rate, entry.rate)
        end
    end
    return rate
end

local function taught(snap, query, name, entry)
    -- Always measured: a per-decision budget used to skip this, so the same state planned a lesson on one tick and
    -- dropped it on the next.
    return memo.get(taughts, snap.self.name, score.signature(snap, ""), name, function()
        local after = ground.choose(lessons.taught(snap, name, entry), query)
        return after ~= nil and after.rate or 0
    end)
end

-- The grounds that set what a lesson is worth, the best I stand on now and the best each lesson I may take opens, are
-- worked out on the planning thread with the plan (supply.needs): ranked in the decision, they held the bot's thread
-- for seconds at a time (online 20261121-102558).
function M.learned(snap, query)
    local found = { rate = standing(snap, query), taught = {} }
    if snap.self.ghost == false and job.masters[snap.self.class] ~= nil then
        local known = unknown(snap)
        for _, entry in ipairs(learning[snap.self.class] or {}) do
            if entry.level <= snap.self.level then
                for _, name in ipairs(entry.names) do
                    if known[name] == nil then
                        found.taught[name] = taught(snap, query, name, entry)
                    end
                end
            end
        end
    end
    return found
end

local function plan(snap, query)
    if plans[snap] ~= nil then
        return plans[snap] or nil
    end
    local best   = nil
    local basket = {}
    if snap.self.ghost == false and job.masters[snap.self.class] ~= nil then
        local known   = unknown(snap)
        local made    = party.pin(snap) == nil and require("brain.planner").latest(snap, query) or nil
        local learned = made ~= nil and made.learned or nil
        local rate    = learned ~= nil and learned.rate or standing(snap, query)
        for _, entry in ipairs(learning[snap.self.class] or {}) do
            local ready, missing = affordable(snap, query, entry)
            if ready then
                local price = entry.money + missing.price
                for name, count in pairs(entry.materials) do
                    price = price +
                        (count - (missing.bought[name] or 0)) * (buyers[name] ~= nil and buyers[name].price or 0)
                end
                for _, name in ipairs(entry.names) do
                    if known[name] == nil then
                        local reached = learned ~= nil and (learned.taught[name] or 0) or
                            taught(snap, query, name, entry)
                        -- Affordable already (affordable), a lasting gain pays its price in the end: the biggest
                        -- gain first, and when to walk for it is weighed apart (worth), as gear is (outfit).
                        local gain    = math.max(0, reached - rate)
                        local net     = teleport.essential[name] and math.huge or gain
                        if net > 0 then
                            for item, count in pairs(entry.materials) do
                                if shops[item] ~= nil or outfits[item] ~= nil then
                                    basket[item] = (basket[item] or 0) + count
                                end
                            end
                        end
                        if best == nil or net > best.value then
                            best = {
                                name = name,
                                value = net,
                                gain = gain,
                                own = missing.bought,
                                price = entry.money + missing.price,
                                fee = entry.money,
                            }
                        end
                    end
                end
            end
        end
    end
    if best ~= nil then
        local held = {}
        for _, item in ipairs(snap.bag.items) do
            held[item.name] = (held[item.name] or 0) + item.count
        end
        local price = 0
        local kinds = 0
        best.bought = {}
        for item, count in pairs(basket) do
            local source = shops[item] or outfits[item]
            local limit  = math.max(source.capacity or 1, 1)
            local target = limit > 1 and math.min(count, limit) or count
            if target > (held[item] or 0) then
                best.bought[item] = target - (held[item] or 0)
                price             = price + best.bought[item] * source.price
                kinds             = kinds + 1
            end
        end
        if price + best.fee > (snap.self.money or 0) or kinds > (snap.bag.capacity or 0) - (snap.bag.used or #snap.bag.items) then
            best.bought = best.own
        end
    end
    if data.journal and best ~= nil then
        log("debug",
            string.format("[brain:learn] bot=%s t=%s map=%s skill=%s net=%.0f gain=%.0f price=%s",
                snap.self.name or "", tostring(snap.now),
                tostring(snap.world.map), tostring(best.name), best.value, best.gain, tostring(best.price)))
    end
    plans[snap] = best or false
    return best
end

function M.has_lesson(snap, query)
    return plan(snap, query) ~= nil
end

-- Going now against learning it on the next servicing, as gear weighs it (outfit): the trip, with the crew waiting,
-- spread over what is left of the lap. A lesson the way home needs is taken whenever it can be reached.
local function worth(snap, query)
    local found  = plan(snap, query)
    local rates  = value.baseline(snap, query)
    local step   = M.next_step(snap, query)
    local arrive = value.arrival(snap, query, step, rates)
    if found.value == math.huge then
        return arrive > 0 and math.huge or 0
    end
    local cost   = value.cost(snap, query, step, rates) * (1 + #party.members(snap))
    local trip   = step.kind == ACTION.MOVE and step.dest ~= nil and value.trip(snap, query, step.dest, rates) or nil
    local window = math.max(ground.lap_left(snap, party.plan(snap, query)), trip ~= nil and trip.time or 0,
        combat.cast(snap) / 1000)
    return found.value * arrive - (cost > 0 and cost / window or 0)
end

function M.pays(snap, query)
    return worth(snap, query) > 0
end

function M.essential(snap, query)
    local found = plan(snap, query)
    return found ~= nil and found.value == math.huge
end

M.low = rest.low

function M.value(snap, query)
    return worth(snap, query) * combat.cast(snap) / 1000
end

-- Whether the lesson would be walked for now, the one rule the tree (errand) and a held invite (group) both ask.
function M.ready(snap, query)
    return M.has_lesson(snap, query) and (#party.members(snap) == 0 or rest.low(snap, query) == false) and
        M.pays(snap, query) and failure.allowed(snap, "LEARN")
end

function M.pending(snap, query)
    if M.ready(snap, query) == false or plan(snap, query).gain <= 0 then
        return nil
    end
    local found = plan(snap, query)
    return {
        gain = found.gain,
        price = found.price,
        net = found.value == math.huge and math.huge or found.gain * ground.lap(party.plan(snap, query)),
        trip = value.cost(snap, query, M.next_step(snap, query), value.baseline(snap, query))
    }
end

local function shopping(found)
    local first = nil
    for name in pairs(found.bought or {}) do
        if first == nil or name < first then
            first = name
        end
    end
    if first == nil then
        return nil
    end
    local source = shops[first] or outfits[first]
    return first, source.capacity and source.capacity > 1 and found.bought[first] or 1, source.npcs
end

function M.next_step(snap, query)
    local found              = plan(snap, query)
    local item, amount, npcs = shopping(found)
    if item ~= nil then
        local spot, move = near.approach(snap, query, npcs)
        if spot ~= nil then
            return { kind = ACTION.SAY, text = string.format("%s %d개 줘", item, amount), gain = item }
        end
        return move or { kind = ACTION.HOLD }
    end
    local master     = job.masters[snap.self.class]
    local spot, move = near.approach(snap, query, { master })
    if spot ~= nil then
        return { kind = ACTION.TALK, npc = master, answers = { LEARN_MENU, found.name, "예" }, spell = found.name }
    end
    return move or { kind = ACTION.HOLD }
end

return M
