local buyers   = require("brain.data.buyers")
local data     = require("brain.data.combat")
local hunting  = require("brain.data.hunting")
local items    = require("brain.data.items")
local magic    = require("brain.data.spells")
local shops    = require("brain.data.shops")
local teleport = require("brain.data.teleport")
local combat   = require("brain.policies.combat")
local danger   = require("brain.policies.danger")
local escort   = require("brain.policies.escort")
local failure  = require("brain.policies.failure")
local ground   = require("brain.policies.ground")
local memo     = require("brain.policies.memo")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local score    = require("brain.policies.score")

local M = {}

local NEUTRAL = { defense = 0, ward = 0, resists = {}, size = "SMALL" }

local sighted = setmetatable({}, { __mode = "k" })

local function visible(snap, query)
    if sighted[snap] ~= nil then
        return sighted[snap]
    end
    local found = {}
    for _, mob in ipairs(snap.world.mobs) do
        if combat.seeks(mob) and mob.x ~= nil and danger.winnable(snap, query, mob) == false then
            table.insert(found, mob)
        end
    end
    sighted[snap] = found
    return found
end

local function earnings(yields)
    local income = 0
    for name, entry in pairs(yields or {}) do
        income = income + (buyers[name] ~= nil and buyers[name].price or 0) * entry.rate
    end
    return income
end

local traded = setmetatable({}, { __mode = "k" })

-- What a coin is worth in exp follows from the ranked grounds alone, and the list stays the same one while
-- nothing moved (ground.ranked): worked out once for a list, not from every floor of every ground each decision.
function M.exchange(snap, query)
    local made  = require("brain.policies.party").pin(snap) == nil and require("brain.planner").latest(snap, query) or
        nil
    local found = nil
    if made ~= nil then
        found = made.exchange or 0
    else
        local ranked = ground.ranked(snap, query)
        found        = traded[ranked]
        if found == nil then
            local best = nil
            for _, entry in ipairs(ranked) do
                for _, floor in ipairs(entry.candidate.floors) do
                    local income = earnings(floor.yields)
                    if income > 0 and floor.rate > 0 and (best == nil or floor.rate / income < best) then
                        best = floor.rate / income
                    end
                end
            end
            found          = best or 0
            traded[ranked] = found
        end
    end
    return found
end

local baselines = setmetatable({}, { __mode = "k" })

function M.baseline(snap, query)
    if baselines[snap] ~= nil then
        return baselines[snap]
    end
    local hunt   = party.plan(snap, query)
    local result = nil
    if hunt == nil or hunt.rate <= 0 then
        result = { value = 0, exchange = M.exchange(snap, query), rate = 0, income = 0 }
    else
        local income = earnings(hunt.yields)
        local rate   = M.exchange(snap, query)
        local lap    = ground.lap(hunt)
        if rate <= 0 and lap > 0 then
            rate = hunt.rate * lap / math.max(snap.self.money or 0, 1)
        end
        local liking = (snap.persona or {}).hunt or 1
        result       = {
            value = (hunt.rate + rate * income) * liking,
            exchange = rate,
            rate = hunt.rate,
            income = income,
            hunt = hunt
        }
    end
    baselines[snap] = result
    return result
end

local sinks = setmetatable({}, { __mode = "k" })

-- A strike that turns hp into damage makes the most of a point of mana, but only so far as mana is what holds
-- it back: where its regeneration covers striking as fast as it can cast, mana is plentiful and worth no more
-- than its refill. Hp does not hold it back: heals, the crew and food bring it back (a warrior ate 720 웅담 a
-- run), and short of hp a warrior swings while hp comes back instead of spending the mana (user, 11-10). A
-- warrior beside its poet struck 건곤대나이 53 times and spent the mana between on 135 백열장 (online group, 12:28).
-- Counted only as often as heals brought hp back, a warrior with no healer in reach held no mana and cast 백열장
-- for its damage, 8,746 times beside 건곤대나이 offline (5,392 alone, run 21:55), and still 113 times alone
-- under 운기 once mana without regeneration was held (run 12:51).
local function sunk(snap, _query, mob)
    local known = sinks[snap]
    if known == nil then
        known = {}
        sinks[snap] = known
    end
    local slot = mob ~= nil and (mob.oid or mob.name) or false
    if known[slot] ~= nil then
        return known[slot] or nil
    end
    local sink = nil
    if mob ~= nil and (mob.hp or 0) > 0 then
        local rates = recovery.rates(snap)
        local pace  = 1000 / combat.cast(snap)
        for _, choice in ipairs(combat.options(snap, mob).strike) do
            if (choice.mp or 0) > 0 and (choice.damage or 0) > 0 then
                local binding = rates.mp > 0 and math.min(1, pace * choice.mp / rates.mp) or 1
                local each    = choice.damage / choice.mp * combat.gain(mob, snap) / mob.hp
                sink          = sink or { each = each, held = each * binding }
                sink.each     = math.max(sink.each, each)
                sink.held     = math.max(sink.held, each * binding)
            end
        end
    end
    known[slot] = sink or false
    return sink
end

local errands = {}

local function errand(snap, query, name, npcs)
    -- Errand time is an estimate, so the start tile is bucketed by screen like supply trips.
    local spot = table.concat(
        { snap.world.map, (snap.world.x or 0) // data.sight.x, (snap.world.y or 0) // data.sight.y }, "|")
    return memo.get(errands, snap.self.name, spot, name, function()
        local maps = {}
        for _, spot in ipairs(query.npcs(npcs)) do
            table.insert(maps, spot.map)
        end
        local route = #maps > 0 and query.route(maps, danger.perilous(snap, query), danger.shunned(snap, query)) or nil
        return route ~= nil and { seconds = 2 * route.cost * (snap.pace.step or data.walk) / 1000 } or
            { seconds = math.huge }
    end).seconds
end

local stocks = setmetatable({}, { __mode = "k" })

local function restock(snap, query, worth, kind, regen)
    local known = stocks[snap] or {}
    if known[kind] == nil then
        local price = regen > 0 and worth.value / regen or math.huge
        local crew  = 1 + #party.members(snap)
        for name, shop in pairs(data.restocked[kind] and shops or {}) do
            local effect   = items[name]
            local restored = effect ~= nil and recovery.restored(snap, effect, kind) or 0
            if restored > 0 then
                local uses  = math.max(shop.uses or 1, 1)
                local stack = restored * uses * math.max(shop.capacity or 1, 1)
                price       = math.min(price, shop.price / (restored * uses) * worth.exchange +
                    combat.cast(snap) / 1000 * worth.value / restored +
                    errand(snap, query, name, shop.npcs) * crew * worth.value / stack)
            end
        end
        known[kind]  = price
        stocks[snap] = known
    end
    return known[kind]
end

local refills = setmetatable({}, { __mode = "k" })

local function refilled(snap, query)
    if refills[snap] ~= nil then
        return refills[snap]
    end
    local worth = M.baseline(snap, query)
    local price = restock(snap, query, worth, "mp", recovery.rates(snap).mp)
    refills[snap] = price
    return price
end

-- A point of mana is worth the more of what it costs to get back and what the best strike would make of it
-- while mana holds that strike back (sunk). The less of the two let a cheap refill price the mana a warrior
-- needed for 건곤대나이.
function M.spend(snap, query, mob)
    local sink  = sunk(snap, query, mob)
    local found = math.max(refilled(snap, query), sink ~= nil and sink.held or 0)
    return found < math.huge and found or 0
end

-- What a point of mana would make in the best strike while mana holds that strike back, mine or the one a crewmate
-- turns my heals into (fuel); nothing without one. Counting only my own, a poet struck by scorpions answered with
-- 화염주 twenty times running beside the rogue whose 필살검무 its heals fed (offline RO+PO seed 1, 589-600s, run
-- 06:38; user 11-11).
function M.held(snap, query, mob)
    local sink = sunk(snap, query, mob)
    return math.max(sink ~= nil and sink.held or 0, M.fuel(snap, query, snap, party.members(snap), mob))
end

function M.targets(snap)
    local found = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.oid ~= nil then
            found[mob.oid] = mob
        end
    end
    return found
end

function M.convertible(member, mob)
    local best = 0
    for _, choice in ipairs(combat.options(member, mob).strike) do
        if (choice.hp or 0) > 0 and (choice.damage or 0) > 0 then
            best = math.max(best, choice.damage / choice.hp)
        end
    end
    return best * combat.gain(mob, member) / math.max(mob.hp or 1, 1)
end

-- The mob a crewmate fights is the one its last battle names, or else one beside it that strikes while it hunts or
-- defends: the battle a warrior shares lags its fights, and a poet that missed it priced the warrior's hp as if it
-- fed no 건곤대나이, healing it late (online group, 14:45, warrior at 1200-3600 of 4769).
function M.fought(snap, member, seen)
    local shared = member.battle
    if type(shared) == "table" and shared.map == snap.world.map and seen[shared.oid] ~= nil then
        return seen[shared.oid]
    end
    if (member.task ~= "DEFEND" and member.task ~= "FIELD") or member.world.x == nil then
        return nil
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and
            math.abs(mob.x - member.world.x) + math.abs(mob.y - member.world.y) == 1 then
            return mob
        end
    end
    return nil
end

-- What one mp of a healer is worth as a heal for a crewmate that turns hp into damage (건곤대나이) in its fight:
-- the poet's mana is the warrior's fuel, which a refill price alone does not see. A crewmate between fights burns
-- its hp on the mobs of this ground all the same, so the mob I weigh stands in for its next one: a poet spent 1560
-- mp on 화염주 while its warrior walked to the next skeleton and had to charge for the heal right after (online
-- group, 16:23). Only a crewmate in the healer's sight is fuelled: one out of sight cannot be healed, and pricing
-- my mana for it left a poet ten tiles from its warrior taking blows without striking back (offline stage supply
-- seed 18, 818-823s). The healer is any crewmate as the leader sees it, so the one it sends to a rescue is priced
-- as that one prices its own strikes. Its mana fuels only the heals that are its own to make (escort.owed).
function M.fuel(snap, query, healer, crew, mob)
    local seen = M.targets(snap)
    local best = 0
    for _, member in ipairs(crew) do
        if member.self.ghost == false and member.world.map == healer.world.map and member.world.x ~= nil and
            healer.world.x ~= nil and math.abs(member.world.x - healer.world.x) <= data.sight.x and
            math.abs(member.world.y - healer.world.y) <= data.sight.y then
            local target = M.fought(snap, member, seen) or mob
            local fuel   = target ~= nil and M.convertible(member, target) or 0
            for _, heal in ipairs(fuel > 0 and combat.options(healer, {}).heal or {}) do
                if heal.others and heal.mp > 0 and heal.hp > 0 then
                    best = math.max(best, heal.hp / heal.mp * fuel)
                end
            end
        end
    end
    return best > 0 and best * escort.owed(snap, query, healer, crew) or 0
end

function M.sip(snap, query, mob)
    local found = M.spend(snap, query, mob)
    local most  = 0
    for _, item in ipairs(combat.buffs(snap).charge == nil and snap.bag.items or {}) do
        local effect = items[item.name]
        if effect ~= nil then
            most = math.max(most, recovery.restored(snap, effect, "mp"))
        end
    end
    if most <= 0 then
        return found
    end
    return math.max(found, combat.cast(snap) / 1000 * M.baseline(snap, query).value / most)
end

function M.restock(snap, query, mob, restored)
    local price = M.spend(snap, query, mob)
    if restored <= 0 then
        return price
    end
    local mp       = snap.self.mp or 0
    local charging = combat.buffs(snap).charge
    local floor    = 0
    local sink     = price
    if sunk(snap, query, mob) ~= nil then
        floor = recovery.opening(snap) or 0
        sink  = sunk(snap, query, mob).each
    elseif mob ~= nil and (mob.hp or 0) > 0 then
        for _, choice in ipairs(combat.options(snap, mob).offense) do
            if (choice.mp or 0) > 0 and (choice.damage or 0) > 0 then
                local each = choice.damage / choice.mp * combat.gain(mob, snap) / mob.hp
                if each > price and each > sink then
                    sink  = each
                    floor = choice.mp
                end
            end
        end
    end
    if charging ~= nil and charging.mp > 0 and mp < charging.mp then
        local unlocked = charging.chance * ((snap.self.max_mp or 0) - mp) / charging.mp * price
        if unlocked > sink then
            floor = charging.mp
            sink  = unlocked
        end
    end
    return math.min(restored, math.max(0, floor - mp)) * sink / restored
end

local powers = {}

function M.power(snap, query, extra)
    return memo.get(powers, snap.self.name, "", score.signature(snap, "") .. "|" .. tostring(extra or 0), function()
        local ability = score.capability(score.rested(snap), query, extra)
        return ability.dps.single * ability.ehp
    end)
end

-- What a hit point I lack costs when I wait for it: no shop sells hp to bots (user 11-19: hunting goes on without
-- hp supplies), so it comes back at what the crew's heals here leave over once the blows on me are covered, and the
-- server's own recovery (recovery.natural), and a dose in my bag is worth the wait it spares. Priced at the shop, a
-- 검황's hp cost what a 빨간시약 did, and it drank one after every 백호참 it struck from a thin bar (offline profile
-- wrpp, user 11-17). Priced at the crew's whole heals, a 검황 under 흉노 striking for 168k a second beside three poets
-- healing 110k took the blows where it stood instead of stepping off them, and fled at a third of its hp 17s in
-- (offline profile wppp seed 0, run 20261119-152424).
function M.food(snap, query, worth)
    return restock(snap, query, worth, "hp", escort.spare(snap, query) + recovery.natural(snap))
end

-- What one hit point costs to get back: the heal I cast, or else the wait for it (food). The heal takes its cast as
-- the wait takes its time, and the cheaper of the two is the price: priced by its mana alone, a warrior's hp came out
-- at 2.48 a point from its own small heal, and its poet cast 자무주 over 태양의기원 with the warrior at 37% (offline
-- WA63+PO65, run 02:05).
-- The heal is the one that brings the most hp back over the time it takes, its cast or the delay before it comes
-- back, whichever is longer: priced by 백호의희원 as if it came back every cast, a 3rd promotion poet's hp cost a third
-- of a point of mana and the blows a 흉노 it drew off its 검황 landed on it next to nothing (user 11-20).
function M.vigor(snap, query, worth, mana)
    local food = M.food(snap, query, worth)
    local cast = combat.cast(snap)
    local mend = nil
    local rate = 0
    for _, heal in ipairs(combat.options(snap, NEUTRAL).heal) do
        local time = math.max(cast, (heal.delay or 0) * 1000)
        if heal.hp > 0 and heal.hp / time > rate then
            mend, rate = { hp = heal.hp, mp = heal.mp, time = time }, heal.hp / time
        end
    end
    if mend ~= nil then
        return math.min(food, mend.mp / mend.hp * mana + mend.time / 1000 * worth.value / mend.hp)
    end
    return food
end

local plains = setmetatable({}, { __mode = "k" })

function M.refill(snap, query, worth)
    if plains[snap] ~= nil then
        return plains[snap]
    end
    local regen = recovery.rates(snap).mp
    local price = regen > 0 and worth.value / regen or math.huge
    for name, shop in pairs(shops) do
        local effect   = items[name]
        local restored = effect ~= nil and recovery.restored(snap, effect, "mp") or 0
        if restored > 0 then
            price = math.min(price, shop.price / restored * worth.exchange)
        end
    end
    plains[snap] = price < math.huge and price or 0
    return plains[snap]
end

-- What a point of mana spent on a strike costs (battle). A bot that gets its mana back by 공력증강 pays its refill as
-- before, and its strikes are no reason to hold mana back (user 11-16: mages and poets charge). One that drinks it back
-- pays the dose, the time the dose it carries takes (pace.use, measured), and its share of the trip a bag of doses
-- makes, as a lap carries its doses from its servicing (ground.lapped). Priced at the dose alone, 40 mana was nothing
-- to a warrior of 1516: it cast 건곤대나이 97 times and drank 174 doses in 100 seconds (online 061552; user 11-16: a
-- warrior or rogue spends its strike whenever it beats a swing).
function M.strike(snap, query, worth)
    -- A crewmate here that pours its mana into mine (공력주입) fills my bar for the casts of its own refill, 공력증강
    -- until it lands, so a point of mine costs no more than that refill spread over my bar (user 11-19: with 공력주입
    -- the striker's mana is free to spend). A strike that drains its bar is poured nothing (aid.transfers).
    local poured = math.huge
    for _, member in ipairs(recovery.draining(snap) and {} or recovery.pourers(snap)) do
        local charge = combat.buffs(member).charge
        poured       = math.min(poured, (1 + 1 / charge.chance) * combat.cast(member) / 1000 * worth.value /
            math.max(snap.self.max_mp or 0, 1))
    end
    return math.min(M.drunk(snap, query, worth), poured)
end

-- What a point of mana costs the bot that drinks it back (drinker, me unless named): the dose, the time the dose takes
-- and its share of the trip a bag of doses makes. A crewmate's is counted with my pace and our plan, which its profile
-- does not carry.
local function sipping(snap, query, worth, who, amount)
    local drink = ((snap.pace or {}).use or 0) / 1000 * worth.value / amount
    local bag   = (((who.bag or {}).capacity or 0) - 2) * recovery.carriable(who, "mp")
    local plan  = party.plan(snap, query)
    local trip  = plan ~= nil and #plan.floors > 0 and ground.servicing(snap, query, plan.floors[1]) or 0
    return drink + (bag > 0 and trip * worth.value / bag or 0)
end

function M.drunk(snap, query, worth, drinker)
    local who   = drinker or snap
    local base  = M.refill(who, query, worth)
    local doses = recovery.doses(who, "mp")
    local dose  = #doses > 0 and doses[#doses].amount or recovery.purchasable(who, "mp")
    if recovery.spells(who).charge ~= nil or dose <= 0 then
        return base
    end
    return base + sipping(snap, query, worth, who, dose)
end

-- What one dose I drink costs me by the same count, whatever else fills my bar: the dose a 공력증강 is cast from after a
-- pour emptied it (aid.pours).
function M.dosed(snap, query, worth, dose)
    local model = query.item ~= nil and query.item(dose.name) or nil
    return (model ~= nil and model.price or 0) * worth.exchange +
        dose.amount * sipping(snap, query, worth, snap, dose.amount)
end

local manas = {}

-- Weighed on the grounds as they stand full with nobody else on them, as the plan of a held ground is (ground.hold),
-- and kept by the plan's key: what moves with time alone is no part of it (user 11-29). Weighed again every five
-- seconds with the regrowth of the floors just emptied, it took 72.6k of the 870.4k instructions of a decision, and
-- kept by the key each bot weighed it one to three times in its first second and not again (offline profile w4pp,
-- two-minute lane, runs 20261129-113418, 20261129-114105 and 20261129-114745; 1,808 of 1,809 rows the same, the other
-- the worth itself).
function M.mana(snap, query)
    local made  = require("brain.policies.party").pin(snap) == nil and require("brain.planner").latest(snap, query) or
        nil
    local found = 0
    if made ~= nil then
        found = made.mana or 0
    else
        local key   = party.key(snap, query)
        local known = manas[snap.self.name]
        if known ~= nil and known.key == key then
            found = known.found
        else
            local full = ground.choose(snap, query, "REFILL", nil, nil, true)
            local dry  = ground.choose(snap, query, "DRY", nil, nil, true)
            local team = party.members(snap)
            if #team > 0 then
                local members = { snap }
                for _, member in ipairs(team) do
                    table.insert(members, member)
                end
                full = ground.party(members, query, "REFILL", true) or full
                dry  = ground.party(members, query, "DRY", true) or dry
            end
            -- Mana is worth what it adds to the best hunt open with it over the best one open without: between grounds
            -- of one tier the denser is hunted (ground.prefer), and set by that pick a rogue's mana was worth 0.84 a
            -- point for a ground 5% better than a denser one, while a better ground was open to it dry (brain unit
            -- test).
            local drain = full ~= nil and ground.drain(full, snap) or 0
            if drain > 0 then
                found = math.max(0, ((full.top or full.rate) - (dry ~= nil and (dry.top or dry.rate) or 0)) / drain)
            end
            manas[snap.self.name] = { key = key, found = found }
        end
    end
    return found
end

function M.deserted(snap, query, action)
    local worth = M.baseline(snap, query)
    local cost  = 0
    local away  = nil
    for _, member in ipairs(party.members(snap)) do
        if member.world.map == snap.world.map and member.world.x ~= nil and member.self.ghost == false then
            local hits = 0
            for _, mob in ipairs(snap.world.mobs or {}) do
                if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 and
                    math.abs(mob.x - member.world.x) + math.abs(mob.y - member.world.y) == 1 then
                    hits = hits + combat.blow(member, mob) / mob.speed * 1000
                end
            end
            if hits > 0 then
                if away == nil then
                    local trip = action ~= nil and action.dest ~= nil and M.trip(snap, query, action.dest, worth) or nil
                    away = trip ~= nil and 2 * trip.time or combat.cast(snap) / 1000
                end
                cost = cost +
                    math.min(1, hits * away / math.max(member.self.hp or 1, 1)) * party.death(snap, query, member, worth)
            end
        end
    end
    return cost
end

function M.stay(snap, query, duration, worth)
    local step    = snap.pace.step or data.walk
    local chances = {}
    for _, mob in ipairs(visible(snap, query)) do
        local chases = mob.speed ~= nil and mob.speed <= step
        local close  = math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) <= data.reach
        table.insert(chances, danger.chance(snap, query, mob, (chases or close) and duration or 0))
    end
    return danger.combine(chances) * party.death(snap, query, snap, worth)
end

function M.peril(snap, query, point)
    local step    = snap.pace.step or data.walk
    local dwell   = combat.cast(snap)
    local range   = math.max(data.sight.x, data.sight.y)
    local chances = {}
    local seen    = {}
    local function add(mob, x, y, weight)
        local dx = math.abs(x - point.x)
        local dy = math.abs(y - point.y)
        if (mob.speed or 0) > 0 and dx <= data.sight.x and dy <= data.sight.y then
            local distance = dx + dy
            local inside   = math.max(0, range - distance) * step + dwell
            local approach = math.max(0, distance - data.reach) * mob.speed
            table.insert(chances, weight * danger.chance(snap, query, mob, inside - approach))
        end
    end
    if point.map == snap.world.map then
        for _, mob in ipairs(visible(snap, query)) do
            seen[mob.id or mob.name] = true
            add(mob, mob.x, mob.y, 1)
        end
    end
    local perils = snap.record.memory.perils or {}
    local peril  = perils[tostring(point.map)] or perils[point.map]
    if type(peril) == "table" and type(peril.stats) == "table" and peril.stats.x ~= nil and
        seen[peril.mob or peril.stats.name] == nil then
        add(peril.stats, peril.stats.x, peril.stats.y, danger.weight(snap, peril))
    end
    return danger.combine(chances)
end

function M.cost(snap, query, action, worth, duration)
    if action == nil then
        return 0
    elseif action.kind == ACTION.MOVE and action.dest ~= nil then
        local trip = M.detour(snap, query, action.dest, worth)
        return trip ~= nil and trip.cost or math.huge
    end
    local time = duration or 0
    return time / 1000 * worth.value + M.stay(snap, query, time, worth)
end

local function segments(origin, route, target)
    local found = {}
    local map   = origin.map
    local x, y  = origin.x, origin.y
    for _, hop in ipairs(route.path or {}) do
        table.insert(found, {
            map = map,
            steps = math.abs(hop.x - x) + math.abs(hop.y - y),
            area = {
                left = math.min(x, hop.x),
                top = math.min(y, hop.y),
                right = math.max(x, hop.x),
                bottom = math.max(y, hop.y)
            }
        })
        map, x, y = hop.dest, hop.ax, hop.ay
    end
    local tx = target ~= nil and target.x or route.x or x
    local ty = target ~= nil and target.y or route.y or y
    table.insert(found, {
        map = map,
        steps = math.abs(tx - x) + math.abs(ty - y),
        area = {
            left = math.min(x, tx),
            top = math.min(y, ty),
            right = math.max(x, tx),
            bottom = math.max(y, ty)
        }
    })
    return found
end

-- Tiles between two areas: a walk from one end of a map to the other is taken as the box its ends span, and a mob
-- where it was seen or anywhere it spawns. With nothing known of where the mob is, it is taken on the walk.
local function apart(walk, area)
    if walk == nil or area == nil then
        return 0
    end
    local dx = math.max(0, area.left - walk.right, walk.left - area.right)
    local dy = math.max(0, area.top - walk.bottom, walk.top - area.bottom)
    return dx + dy
end

local nativity = {}

local function natives(perilous, query, map)
    local key = table.concat(perilous, ",")
    if nativity.key ~= key then
        nativity = { key = key, maps = {} }
    end
    local known = nativity.maps[map]
    if known == nil then
        known = {}
        for _, id in ipairs(perilous) do
            if query.native(map, id) then
                local mob  = hunting.mobs[id]
                local area = nil
                for _, spot in ipairs(mob ~= nil and query.spawns(map, { mob.name }) or {}) do
                    area = area or { left = spot.left, top = spot.top, right = spot.right, bottom = spot.bottom }
                    area = {
                        left = math.min(area.left, spot.left),
                        top = math.min(area.top, spot.top),
                        right = math.max(area.right, spot.right),
                        bottom = math.max(area.bottom, spot.bottom)
                    }
                end
                table.insert(known, { mob = mob, weight = 1, area = area })
            end
        end
        nativity.maps[map] = known
    end
    return known
end

local function tile(x, y)
    return x ~= nil and y ~= nil and { left = x, top = y, right = x, bottom = y } or nil
end

local function threats(snap, query, map)
    local found = {}
    if map == snap.world.map then
        for _, mob in ipairs(visible(snap, query)) do
            table.insert(found, { mob = mob, weight = 1, area = tile(mob.x, mob.y) })
        end
    else
        for _, entry in ipairs(natives(danger.perilous(snap, query), query, map)) do
            table.insert(found, entry)
        end
    end
    local seen = (snap.record.memory.perils or {})[tostring(map)] or (snap.record.memory.perils or {})[map]
    if type(seen) == "table" then
        local mob = hunting.mobs[seen.mob] or seen.stats
        if mob ~= nil then
            local stats = type(seen.stats) == "table" and seen.stats or {}
            table.insert(found, {
                mob = mob,
                weight = danger.weight(snap, seen),
                period = danger.period(seen),
                area = tile(stats.x, stats.y)
            })
        end
    end
    return found
end

function M.exposure(snap, query, parts)
    local step   = snap.pace.step or data.walk
    local all    = {}
    local native = {}
    local period = 0
    for _, part in ipairs(parts) do
        for _, threat in ipairs(threats(snap, query, part.map)) do
            local distance = apart(part.area, threat.area)
            local chance   = threat.weight * danger.passing(snap, query, threat.mob, distance, part.steps * step)
            table.insert(all, chance)
            if threat.period == nil then
                table.insert(native, chance)
            elseif chance > 0 then
                period = math.max(period, threat.period)
            end
        end
    end
    return danger.combine(all), danger.combine(native), period
end

local routes = {}

local function plans(snap, query, dest, origin)
    local shunned  = danger.shunned(snap, query)
    local perilous = party.perilous(snap, query)
    local base     = table.concat({ snap.world.map, table.concat(shunned, ","), #perilous }, "|")
    -- Routes start from the bot's tile; on large maps the best first hop changes with it.
    -- A map-only key reused a route from the other side of the map and bounced the leader 3178<->3180.
    local from     = origin or snap.world
    local key      = table.concat({ origin ~= nil and origin.map or "", tostring(from.x), tostring(from.y),
        tostring(dest.map), table.concat(dest.maps or {}, ","), table.concat(dest.names or {}, ",") }, "|")
    local where    = { map = dest.map, maps = dest.maps, names = dest.names }
    local found    = memo.get(routes, snap.self.name, base, key, function()
        local found = {
            { route = query.path(where, perilous, shunned, origin), risky = false },
            { route = query.path(where, nil, nil, origin), risky = true },
        }
        return (found[1].route ~= nil or found[2].route ~= nil) and found or false
    end)
    return found or { { risky = false }, { risky = true } }
end

local function lands(snap, dest, targets)
    if targets == nil or #targets == 0 then
        return false
    end
    local wanted = {}
    for _, map in ipairs(dest.maps or {}) do
        wanted[map] = true
    end
    for _, name in ipairs(dest.names or {}) do
        wanted[name] = true
    end
    if dest.map ~= nil then
        wanted[dest.map] = true
    end
    for _, target in ipairs(targets) do
        if wanted[target] ~= nil then
            return target
        end
    end
    return nil
end

function M.leap(snap, dest)
    local known = {}
    for _, learned in ipairs(snap.spells or {}) do
        known[learned.name] = true
    end
    for _, spell in ipairs(teleport.spells) do
        local ready = known[spell.name] and (spell.ghost == true) == snap.self.ghost and
            (snap.self.mp or 0) >= (spell.mp or 0)
        local land  = ready and lands(snap, dest, spell.returns and teleport.returns[snap.self.nation] or spell.to) or
            nil
        if land ~= nil then
            return { spell = spell, land = land }
        end
    end
    if snap.self.ghost then
        return nil
    end
    local held = {}
    for _, item in ipairs(snap.bag.items) do
        held[item.name] = true
    end
    for _, item in ipairs(teleport.items) do
        local land = held[item.name] and
            lands(snap, dest, item.returns and teleport.returns[snap.self.nation] or item.to) or nil
        if land ~= nil then
            return { item = item, land = land }
        end
    end
    return false
end

local function walk(snap, query, dest, worth, origin, best)
    local target = dest.x ~= nil and dest or nil
    local loss   = party.death(snap, query, snap, worth)
    local step   = snap.pace.step or data.walk
    local start  = origin or { map = snap.world.map, x = snap.world.x, y = snap.world.y }
    for _, plan in ipairs(plans(snap, query, dest, origin)) do
        if plan.route ~= nil then
            local parts = segments(start, plan.route, target)
            local steps = 0
            for _, part in ipairs(parts) do
                steps = steps + part.steps
            end
            local time                  = math.max(plan.route.cost, steps) * step / 1000
            local chance, fixed, period = M.exposure(snap, query, parts)
            local risk                  = chance * loss
            local cost                  = time * worth.value + risk
            local turned                = false
            for _, part in ipairs(plan.risky and best ~= nil and parts or {}) do
                turned = turned or danger.fled(snap, part.map)
            end
            if turned == false and (best == nil or cost < best.cost) then
                best = {
                    cost = cost,
                    time = time,
                    risk = risk,
                    chance = chance,
                    decay = risk - fixed * loss,
                    period = period,
                    risky = plan.risky,
                    route = plan.route
                }
            end
        end
    end
    return best
end

function M.trip(snap, query, dest, worth)
    local best = nil
    local jump = dest.x == nil and M.leap(snap, dest) or nil
    if jump ~= nil then
        local time = (combat.cast(snap) + data.transfer) / 1000
        best = {
            route = type(jump.land) == "number" and { dest = jump.land } or nil,
            cost = time * worth.value + M.stay(snap, query, time * 1000, worth),
            time = time,
            risk = 0,
            chance = 0,
            decay = 0,
            period = 0,
            risky = false,
            leap = true
        }
    end
    return walk(snap, query, dest, worth, nil, best)
end

-- What an errand gains it gains only by getting there alive: its trip's risk is the death's loss alone, and with the
-- gear weighed whole, a rogue walked for it past 황담비 at the gate of 대각봉1 with a death all but sure (risk 2.08M)
-- and died there, as did three mages, five deaths in one run (online 201514).
function M.arrival(snap, query, action, worth)
    if action == nil or action.kind ~= ACTION.MOVE or action.dest == nil then
        return 1
    end
    local trip = M.trip(snap, query, action.dest, worth)
    return trip ~= nil and 1 - (trip.chance or 0) or 0
end

function M.recoiling(snap, query, dest)
    local fleeing = snap.record.memory.fleeing
    if fleeing == nil or snap.now >= fleeing.ends or fleeing.map == snap.world.map or dest.maps == nil then
        return false
    end
    local route = query.route(dest.maps)
    local hop   = route ~= nil and route.path ~= nil and route.path[1] or nil
    return hop ~= nil and hop.dest == fleeing.map
end

function M.objective(snap, query)
    local order = snap.record.memory.order
    if order ~= nil and snap.self.ghost == false and failure.remaining(snap, "ORDER") == 0 then
        if order.task == "GO" then
            return { task = "ORDER", dest = order.dest }
        elseif order.task == "HUNT" then
            local maps = {}
            for _, habitat in ipairs(query.habitats(order.names or {})) do
                table.insert(maps, habitat.id)
            end
            return { task = "ORDER", dest = #maps > 0 and { maps = maps } or nil }
        end
    end
    local hunt = party.plan(snap, query)
    return { task = "FIELD", dest = hunt ~= nil and { maps = { hunt.floors[1].map } } or nil }
end

function M.detour(snap, query, dest, worth)
    local trip = M.trip(snap, query, dest, worth)
    local goal = M.objective(snap, query).dest
    if trip == nil or goal == nil or (trip.route == nil and dest.x == nil) then
        return trip
    end
    local route   = trip.route or {}
    local spot    = dest.spots ~= nil and dest.spots[route.dest] or nil
    local arrival = {
        map = route.dest or dest.map or snap.world.map,
        x = dest.x or (spot ~= nil and spot.x) or route.x or snap.world.x,
        y = dest.y or (spot ~= nil and spot.y) or route.y or snap.world.y
    }
    local inside  = 0
    local landed  = route.path ~= nil and route.path[#route.path] or nil
    local enter_x = route.x or (landed ~= nil and landed.ax) or nil
    local enter_y = route.y or (landed ~= nil and landed.ay) or nil
    if spot ~= nil and enter_x ~= nil and enter_y ~= nil then
        local range = math.min(data.sight.x, data.sight.y)
        local steps = math.abs(spot.x - enter_x) + math.abs(spot.y - enter_y)
        inside      = math.max(0, steps - range) * (snap.pace.step or data.walk) / 1000
    end
    local onward = walk(snap, query, goal, worth, arrival)
    local direct = walk(snap, query, goal, worth)
    if onward == nil or direct == nil then
        return trip
    end
    local time = math.max(0, trip.time + inside + onward.time - direct.time)
    local risk = math.max(0, trip.risk + onward.risk - direct.risk)
    return {
        cost = time * worth.value + risk,
        time = time,
        risk = risk,
        chance = trip.chance,
        decay = trip.decay,
        period = trip.period,
        risky = trip.risky,
        route = trip.route
    }
end

function M.patience(trip, worth)
    if trip == nil or trip.decay <= 0 or trip.period <= 0 then
        return 0
    end
    local period = trip.period / 1000
    if worth.value <= 0 then
        return period
    end
    return math.max(0, period * math.log(trip.decay * math.log(2) / (worth.value * period), 2))
end

return M
