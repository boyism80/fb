local buyers   = require("brain.data.buyers")
local data     = require("brain.data.combat")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local danger   = require("brain.policies.danger")
local escort   = require("brain.policies.escort")
local ground   = require("brain.policies.ground")
local near     = require("brain.policies.near")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local score    = require("brain.policies.score")
local value    = require("brain.policies.value")

local M = {}

local function ahead(snap, query)
    local maps = { snap.world.map }
    if snap.record.death ~= nil then
        table.insert(maps, snap.record.death.map)
    end
    local dest = value.objective(snap, query).dest
    for _, map in ipairs(dest ~= nil and (dest.maps or { dest.map }) or {}) do
        table.insert(maps, map)
    end
    return maps
end

local function outside(snap, query)
    local plan = party.plan(snap, query)
    if plan == nil then
        return false
    end
    for _, floor in ipairs(plan.floors) do
        if floor.map == snap.world.map then
            return false
        end
    end
    return true
end

-- Topping up before going in is done at the entrance, where the group gathers anyway. Doing it anywhere
-- outside the ground made a member on an errand stop for 3% of its hp and walk to a crewmate to be healed
-- (RO+PO, 680s).
local function at_gate(snap, query, plan)
    return plan ~= nil and outside(snap, query) and
        (#party.members(snap) == 0 or snap.world.map == party.entry_gate(snap, query, plan))
end

-- Topping up at the gate is worth a cast or a bite only when at least half of it is used, as a healer weighs
-- its heal for a crewmate. With every missing point topped up, a warrior one hp short cast its cure,
-- drank 동동주 for the mana, lost the point again and kept its poet waiting (pair enters from the gate).
local function toppable(snap)
    local deficit = snap.self.max_hp - snap.self.hp
    local heal    = recovery.heal(snap)
    local useful  = heal ~= nil and recovery.useful(heal.hp, deficit, snap.self.max_hp) >= 0
    for _, dose in ipairs(recovery.doses(snap, "hp")) do
        useful = useful or recovery.useful(dose.amount, deficit, snap.self.max_hp) >= 0
    end
    return useful
end

-- Two volleys are those of the mobs on me now when they strike harder than the plan foresaw: held to the plan's
-- peak, a rogue with 75 웅담 fought at half its hp, ate one only under 1,560, and with a fourth mob on it (two
-- volleys 1,768) fled at 1,659 before it was low enough to eat, eight flights in 15 minutes over four grounds
-- (offline solo rogue 70 seed 6, 767s, run 06:28).
local function volleys(snap, plan)
    return 2 * math.max(plan ~= nil and plan.peak or 0, battle.burst(snap))
end

-- The crowd the ground brings comes for whoever stands in front of the crew (party.vanguard_name), or for me alone; a
-- crewmate behind it meets the blows of the mobs about it, never the crowd's, and is short only as near its death as
-- those take it (user 11-20 and 11-21: a poet keeps its hp low, keeps out of reach, and heals itself only when it is
-- about to die, as its striker's hp is always worth more). Held to the crowd of 흉노족5-, two volleys of 4,394,216
-- against its 752,400 hp, a 진선 was short at any hp below full and healed itself while its 검황 at 31% was ended
-- (online 20261121-083555, 08:40:05-14).
-- A striker whose strike spends hp keeps its bar for the crowd wherever it stands, as the strike deals what the bar
-- holds (user 11-29: the crowd for the one in front and for every striker paying its strike with hp). The hp that
-- keeps me alive (alive) is held so too: held to the crowd of 흉노족5- in all of us, two volleys of 2,694,951 over a
-- 진선's 752,400 hp, any hp a 진선 lacked counted as its death spared, and a 진선 at 31% healed itself, and the other
-- 진선 healed it, while their 검성 stood at a tenth of its bar (online 20261128-192843, 19:30:54-19:31:04; 106
-- heals of a poet's own or the other's while the 검성 was hurt in two runs, each with a 진선's line above its bar).
local function crowded(snap, query, plan)
    local front = #party.members(snap) == 0 and snap.self.name or party.vanguard_name(snap, query)
    return (front == nil or front == snap.self.name or combat.bleeds(snap)) and volleys(snap, plan) or
        2 * battle.burst(snap)
end

-- What my next 공력증강 takes is hp a healer needs once its bar is down to the mana that brings that hp back: the charge
-- leaves me at its floor where I hold less than it takes, and the heals that keep me above the worst blow in my sight
-- after it are cast from the bar the charge would throw away. Left to the heals weighed among the crew, a 진선 came to
-- its 공력증강 at the 47% of its hp its last one had left and was left at 100 to 34,000 hp 53 times of 545, 42 of them
-- with no more than 25,000 mana (offline profile w4pp, 24 8-minute seeds, run 20261125-163712).
local function owed(snap, query)
    local charge = combat.buffs(snap).charge
    local heal   = recovery.heal(snap)
    if charge == nil or heal == nil or heal.hp <= 0 or heal.mp <= 0 or score.healer(snap, query) == false then
        return 0
    end
    local kept = charge.cost + math.max(battle.reachable(snap), 2 * battle.burst(snap))
    local lack = kept - snap.self.hp
    return lack > 0 and recovery.spendable(snap) <= lack / heal.hp * heal.mp and kept or 0
end

-- The hp coming before the ground (extra) answers what the ground asks of me, never the mobs about me here.
local function short(snap, query, extra)
    local threat = danger.threat(snap, ahead(snap, query))
    local plan   = party.plan(snap, query)
    local crew   = escort.present(snap, query)
    local hp     = snap.self.hp + escort.ready(crew, combat.cast(snap))
    local later  = hp + extra
    return snap.self.hp < snap.self.max_hp and
        ((at_gate(snap, query, plan) and toppable(snap)) or
            (threat > 0 and later <= threat) or
            hp <= battle.reachable(snap) or hp <= 2 * battle.burst(snap) or later <= crowded(snap, query, plan) or
            later <= ground.need(snap, query) or hp <= battle.need(snap, query) or snap.self.hp < owed(snap, query))
end

local function low(snap, query)
    return short(snap, query, 0)
end

local awaits = setmetatable({}, { __mode = "k" })

-- The hp the crewmates waiting at the entrance give me once I walk there on my way to the ground, as far as their mana
-- lasts, when I keep alive on the way by my own hp. The walk is made either way, so recovering here first only adds
-- its time: a 검황 that fled to 8153 at 52,901 of 1,401,200 hp cast its 200 hp cure there for 44s before it walked
-- the 190s back to its two poets at the entrance (offline profile wrpp seed 1, 299-343s, run 20261120-123919; user
-- 11-20: the crew's heal at the entrance is a way to recover, taken when it comes sooner).
local function awaited(snap, query)
    if awaits[snap] ~= nil then
        return awaits[snap]
    end
    local plan  = party.plan(snap, query)
    local found = 0
    if plan ~= nil and outside(snap, query) and value.objective(snap, query).task == "FIELD" then
        local gate    = party.entry_gate(snap, query, plan)
        local waiting = {}
        for _, member in ipairs(party.members(snap)) do
            if member.self.ghost == false and member.world.map == gate then
                table.insert(waiting, member)
            end
        end
        local route = gate ~= snap.world.map and #waiting > 0 and query.route({ gate }) or nil
        if route ~= nil then
            local maps = { snap.world.map }
            for _, hop in ipairs(route.path or {}) do
                table.insert(maps, hop.dest)
            end
            if snap.self.hp > danger.threat(snap, maps) then
                found = math.min(escort.crew(waiting, query).stock, snap.self.max_hp - snap.self.hp)
            end
        end
    end
    awaits[snap] = found
    return found
end

M.outside = outside

M.low = low

-- Whether short hp holds me where I stand, the crew waiting at the entrance counted as a way to recover.
function M.holds(snap, query)
    if low(snap, query) == false then
        return false
    end
    local extra = awaited(snap, query)
    return extra <= 0 or short(snap, query, extra)
end

function M.charge(snap)
    return { kind = ACTION.CAST, slot = recovery.spells(snap).charge.slot }
end

function M.dose(doses, deficit)
    for _, entry in ipairs(doses) do
        if entry.amount >= deficit then
            return entry.name
        end
    end
    return doses[#doses].name
end

local function thanks(snap)
    return { kind = ACTION.SAY, text = data.shrine.words, expect = { hp = snap.self.max_hp } }
end

function M.go_shrine(snap, query)
    local spot, move = near.approach(snap, query, data.shrine.npcs)
    return spot ~= nil and thanks(snap) or move
end

function M.shrine_near(snap, query)
    return near.approach(snap, query, data.shrine.npcs) ~= nil
end

function M.thank(snap)
    return thanks(snap)
end

-- What the crewmates beside me heal per second, under blows or not: their heal is there for me either way, so my own
-- heal or bite is worth its turn only past it (user 11-29: beside a poet a striker's own recovery means little, a
-- swing means more). Counted only under blows (mending), a 검성 beside two 진선 cast 누리의기원 in 115 of 136
-- decisions below its bar with no mob beside it and drank its potions for more (online 20261128-153653), and food was
-- never skipped, as no mob beside me and blows on me never come together.
-- A healer is healed by the crew's other healers only when its life is at stake (user 11-20: the striker first, poets
-- each other only in danger), so their heals stand for none of its own: counted for it, a 진선 its 공력증강 had left
-- at 100 hp beside another 진선 took its own 봉황의기원 for no help, and walked to the shrine away from its crew
-- (online 20261128-171951, 17:22:01; 20261128-162703, 16:29:52).
local function beside(snap, query)
    local crew = escort.present(snap, query)
    return crew ~= nil and score.healer(snap, query) == false and crew.heal or 0
end

function M.edible(snap, query)
    local worth = value.baseline(snap, query)
    local hurt  = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
            local _, high = combat.spread(snap, mob)
            hurt = hurt + high * combat.cast(snap) / math.max(mob.speed or 1, 1)
        end
    end
    -- Food is skipped only when a crewmate beside me would heal me. Skipping it whenever a healer
    -- existed anywhere left "walk to the healer" as the only choice even for a poet that could not cast
    -- on a no-magic map (RO+PO, 680s).
    local found = {}
    if hurt <= 0 and beside(snap, query) > 0 then
        return found
    end
    -- A bite is worth what it really refills, up to the hp missing, at what that hp costs to wait for (value.vigor): no
    -- shop sells hp to bots (user 11-19), so beside the crew's heals a small bite is not worth its cast, and alone the
    -- server's own recovery is so slow that any bite is, as for a 1 hp commoner holding potatoes (state pure 11).
    -- Eaten unweighed short of the need, as anything else once cost a trip, a 검황 at 17% of its hp beside its two poets
    -- drank 40 팔과탕 of 1,000 hp each in four seconds (offline profile wrpp, run 20261119-140229).
    local deficit = snap.self.max_hp - snap.self.hp
    local time    = combat.cast(snap) / 1000 * worth.value
    local heal    = recovery.heal(snap)
    local each    = value.vigor(snap, query, worth, value.mana(snap, query))
    if heal ~= nil and heal.hp > 0 then
        each = math.max(each, heal.mp / heal.hp * value.spend(snap, query, nil))
    end
    for _, entry in ipairs(recovery.doses(snap, "hp")) do
        local sale = buyers[entry.name] ~= nil and buyers[entry.name].price or 0
        if entry.amount > hurt and math.min(entry.amount, deficit) * each > sale * worth.exchange + time then
            table.insert(found, entry)
        end
    end
    return found
end

-- What the crewmates beside me heal per second, counted only while I am under blows: then they heal to save
-- me, while out of a fight they weigh my hp against food and their own mana and may well not cast. Counting
-- them then left a rogue short of 122 hp waiting 147s beside a poet that never healed it (offline, profile
-- 50+65 form); out of a fight I use my own cure or food, or just go on.
function M.mending(snap, query)
    local crew = escort.present(snap, query)
    return crew ~= nil and battle.pressed(snap) and crew.heal or 0
end

function M.buffed(snap, name)
    for _, buff in ipairs(snap.buffs or {}) do
        if buff == name then
            return true
        end
    end
    return false
end

local function copy(source, changes)
    local result = {}
    for key, entry in pairs(source) do
        result[key] = entry
    end
    for key, entry in pairs(changes) do
        result[key] = entry
    end
    return result
end

-- The bar topped up to before a ground: the whole of it less the mana that heals back what a 공력증강 costs, which the
-- 공력증강 itself brings. Where a crew stands before its next floor the same bar is asked of it (muster).
function M.gate_mana(who)
    local charge = combat.buffs(who).charge
    local mend   = recovery.heal(who)
    local back   = charge ~= nil and mend ~= nil and mend.hp > 0 and math.ceil(charge.cost / mend.hp) * mend.mp or 0
    return recovery.ceiling(who) - back
end

function M.mana_need(snap, query)
    if outside(snap, query) then
        return M.gate_mana(snap)
    end
    -- Beside a crewmate that pours its mana into mine the bar is not topped up for the fights ahead: each strike drinks
    -- what it lacks (battle.candidates), and the room left is what a pour fills (recovery.frugal). The bar a plan counts
    -- on stays the whole bar (recovery.ceiling): counted at the least a strike needs, a 검황's crew of four took a weaker
    -- ground, 93M exp against 184M over the same three seeds (offline profile wppp, runs 20261124-175742 and 181012).
    if recovery.frugal(snap) and recovery.draining(snap) == false then
        return recovery.least(snap) or 0
    end
    local plan = ground.choose(snap, query)
    return math.min(recovery.ceiling(snap), math.max(recovery.least(snap) or 0, plan ~= nil and plan.spend or 0))
end

-- The hp I need to go on with what I do: the most of what the threat ahead, the ground's entry, the fight and two
-- volleys of the mobs on me ask for, outside the ground as inside it (user 11-20: a healer keeps the hp that keeps it
-- alive, and the bar outside left a poet topping itself up by the entrance after its crew had gone in). The hp of the
-- next 공력증강 is not kept: the charge waits where it would leave me to a blow, or goes under 금강불체
-- (recovery.exposed; user 11-20: hp for the next charge is more than a poet needs).
function M.need(snap, query)
    return math.max(M.asked(snap, query), snap.self.hp <= data.shrine.limit and data.shrine.limit + 1 or 1)
end

local function alive(snap, query)
    local plan = party.plan(snap, query)
    return math.max(danger.threat(snap, ahead(snap, query)), ground.need(snap, query), battle.need(snap, query),
        battle.reachable(snap), crowded(snap, query, plan))
end

-- What I do asks that hp of me, and under it I stop for hp: the shrine's bar on top of it (need) is what the shrine
-- gives a bot it heals, 101 for one of 100 hp at any hp, and tells its full bar from none (brain unit probe 11-23).
function M.asked(snap, query)
    return math.max(alive(snap, query), owed(snap, query))
end

-- The hp that keeps me alive is my need without what my next 공력증강 takes (owed), and a death a heal spares is
-- counted only up to it (mend; user 11-28: a crewmate's hp is kept only above what would end it, the striker's bar
-- full). Counted up to the charge's hp, a 진선 at 48% of its bar whose need was 62% from its charge alone was worth
-- 12.7M a heal against 208k for its 검황 at 18% (offline profile w4pp seed 9, 246.3s, run 20261128-093427), and online
-- a poet healed the other nine times running while their 검황 stood at a tenth of its bar (online 11-28, 18:48).
function M.safe(snap, query)
    return math.max(alive(snap, query), snap.self.hp <= data.shrine.limit and data.shrine.limit + 1 or 1)
end

-- Hp brought back to one of us below the hp that keeps it alive (safe, posted by each crewmate of itself) is worth its
-- share of that hp of its death, by the share my heal is of all that brings its hp back the while, or the share of the two
-- volleys on it the heal lifts it out of, whichever is more, the same for me and for a crewmate (user 11-20). My cure
-- or bite counted as if it alone filled its share of the need, a 검황 beside two poets healing it 70k a second cast
-- its 200 hp 하늘의기원 and drank 73 마법의시약 for it, standing among the 흉노 that shut it in (offline profiles trio3
-- and wrpp, run 20261119-143649); a poet weighed its own cure at 400 times a heal on its 검황 that needed it more,
-- one by its need and the other by the hp alone (offline profile wrpp, run 20261119-152424). A walk to the shrine is
-- all of it.
function M.mend(snap, query, member, current, amount, own, flow, blows, worth)
    local need  = member == snap and M.safe(snap, query) or (member.safe or 0)
    local given = math.min(amount, math.max(0, math.min(need, member.self.max_hp or 0) - current))
    local saved = 0
    if blows > 0 then
        local before = math.max(0, math.min(1, (2 * blows - current) / blows))
        local after  = math.max(0, math.min(1, (2 * blows - current - amount) / blows))
        saved        = before - after
    end
    local share = own > 0 and own / (own + flow) or 1
    return math.max(need > 0 and given / need * share or 0, saved) * party.death(snap, query, member, worth)
end

function M.worth(snap, query, action, healing)
    local worth = value.baseline(snap, query)
    local cast  = combat.cast(snap)
    local gain  = 0
    local time  = action.kind == ACTION.CAST and cast or action.kind == ACTION.USE and cast or 0
    if healing == false then
        local deficit = math.max(0, recovery.ceiling(snap) - (snap.self.mp or 0))
        for _, entry in ipairs(action.kind == ACTION.USE and recovery.doses(snap, "mp") or {}) do
            if entry.name == action.item then
                deficit = math.min(deficit, entry.amount)
            end
        end
        gain       = value.mana(snap, query) * deficit
        -- Mana my missing hp needs for heals is worth the food those heals spare, and with no food left the heal it
        -- lets me cast: valued by the hunting alone, which counts mana spent in fights only, a warrior that healed
        -- with its mana let it run down with 932 홍주 in its bag, ate its last 웅담 under blows and fled at 138 mp
        -- (offline WA seed 0, 722s, run 19:06).
        local mend = recovery.heal(snap)
        local mp   = snap.self.mp or 0
        if mend ~= nil and mend.mp > 0 and mend.hp > 0 and snap.self.hp < snap.self.max_hp then
            local need  = (snap.self.max_hp - snap.self.hp) / mend.hp * mend.mp
            local short = math.max(0, math.min(deficit, need - mp))
            local food  = #recovery.doses(snap, "hp") > 0 and value.food(snap, query, worth) or math.huge
            if short > 0 and food < math.huge then
                gain = math.max(gain, short * mend.hp / mend.mp * food)
            elseif short > 0 and mend.slot ~= nil and mend.mp <= mp + deficit then
                local filled = copy(snap, { self = copy(snap.self, { mp = mp + deficit }) })
                gain         = math.max(gain, M.worth(filled, query, { kind = ACTION.CAST, slot = mend.slot }, true))
            end
        end
        -- A charge refills and costs hp only on success (server spell 4002), so both weigh by its chance. Valued as
        -- a sure refill, it beat a poet's own 5000 hp heal under three skeletons: three charges failed, the fourth
        -- left it at 918 hp and it fled (WA+PO 세작 seed 0, 282-283s).
        local charge = combat.buffs(snap).charge
        local slot   = recovery.spells(snap).charge
        if action.kind == ACTION.CAST and charge ~= nil and slot ~= nil and action.slot == slot.slot then
            local blows = battle.burst(snap)
            local risk  = 0
            if blows > 0 then
                local paid   = snap.self.hp - recovery.charged(snap)
                local before = math.max(0, math.min(1, (2 * blows - snap.self.hp) / blows))
                local after  = math.max(0, math.min(1, (2 * blows - snap.self.hp + paid) / blows))
                risk         = charge.chance * (after - before)
            end
            gain = gain * charge.chance - risk * party.death(snap, query, snap, worth)
        end
        if low(snap, query) then
            worth = { value = 0, exchange = worth.exchange, rate = worth.rate, income = worth.income }
        end
    else
        local need    = M.need(snap, query)
        local deficit = math.max(0, math.min(need, snap.self.max_hp) - snap.self.hp)
        local heal    = recovery.heal(snap)
        local doses   = recovery.doses(snap, "hp")
        local amount  = deficit
        if action.kind == ACTION.CAST and heal ~= nil then
            amount = math.min(deficit, heal.hp)
        elseif action.kind == ACTION.USE and #doses > 0 then
            amount = math.min(deficit, doses[#doses].amount)
        end
        local own = time > 0 and amount * 1000 / time or 0
        gain      = M.mend(snap, query, snap, snap.self.hp, amount, own,
            escort.healing(snap, query) + recovery.natural(snap),
            danger.fatal(snap, query) == nil and battle.burst(snap) or 0, worth)
        -- Below the need a quick cure or bite costs no time, since nothing else is done until it is over. The walk
        -- to the shrine lasts long enough to be weighed: valued at no time, a commoner hit for 6 of its 43 hp
        -- walked 135s to the shrine (job gather_offering, online).
        if snap.self.hp < need and action.kind ~= ACTION.MOVE then
            worth = { value = 0, exchange = worth.exchange, rate = worth.rate, income = worth.income }
        end
    end
    local spent = value.cost(snap, query, action, worth, time)
    if data.journal then
        log("debug",
            string.format(
                "[brain:restval] bot=%s map=%s kind=%s item=%s gain=%.0f cost=%.0f mana=%.3f worth=%.0f hp=%s mp=%s ceiling=%s",
                snap.self.name or "", tostring(snap.world.map), tostring(action.kind), tostring(action.item), gain, spent,
                value.mana(snap, query),
                worth.value, tostring(snap.self.hp), tostring(snap.self.mp), tostring(recovery.ceiling(snap))))
    end
    return gain - spent
end

local function cure_of(snap)
    return recovery.mending(snap, snap.self.max_hp - snap.self.hp)
end

-- My own heal is worth its cast only where it brings back more than the crewmates beside me heal in that time (beside;
-- user 11-29: with a poet beside, a warrior's heal skill is never cast, 봉황의기원 against its own).
function M.cure_helps(snap, facts)
    local cure = cure_of(snap)
    if cure == nil then
        return false
    end
    return cure.hp > beside(snap, facts) * combat.cast(snap) / 1000
end

function M.cure_beats_food(snap, facts)
    local cure     = cure_of(snap)
    local deficit  = math.max(1, snap.self.max_hp - snap.self.hp)
    local exchange = value.baseline(snap, facts).exchange
    local most     = 0
    local cheapest = math.huge
    for _, dose in ipairs(M.edible(snap, facts)) do
        local sale = buyers[dose.name] ~= nil and buyers[dose.name].price or 0
        most       = math.max(most, dose.amount)
        cheapest   = math.min(cheapest, sale * exchange / math.min(dose.amount, deficit))
    end
    local mana = math.max(value.spend(snap, facts, nil), value.held(snap, facts, nil))
    return cure.hp >= most and cure.mp * mana / math.min(cure.hp, deficit) <= cheapest
end

function M.cure_leaves_prime(snap)
    return cure_of(snap).mp + recovery.prime(snap) <= recovery.free(snap)
end

function M.cast_cure(snap)
    return { kind = ACTION.CAST, slot = cure_of(snap).slot }
end

function M.drink(snap, facts)
    local top = recovery.frugal(snap) and M.mana_need(snap, facts) or recovery.ceiling(snap)
    return { kind = ACTION.USE, item = M.dose(recovery.doses(snap, "mp"), top - (snap.self.mp or 0)) }
end

-- A bar short of a 공력증강 is drunk up to what the 공력증강 costs, as it is stocked for (supply refilled): the charge
-- fills the rest. Drunk for the whole bar, the dose was the largest carried, and poets drank 마법의시약, which no shop
-- sells, 29 times in 72 minutes (offline profile wppp, run 20261124-114421); with a pour before a charge (aid.pour)
-- that drink comes at every pour.
function M.sip(snap)
    local short = recovery.spells(snap).charge.mp - (snap.self.mp or 0)
    return { kind = ACTION.USE, item = M.dose(recovery.doses(snap, "mp"), short) }
end

function M.surge_ready(snap)
    local surge = recovery.spells(snap).surge
    return surge ~= nil and (snap.self.mp or 0) >= surge.mp and M.buffed(snap, surge.name) == false
end

function M.cast_surge(snap)
    return { kind = ACTION.CAST, slot = recovery.spells(snap).surge.slot }
end

function M.eat(snap, facts)
    return { kind = ACTION.USE, item = M.dose(M.edible(snap, facts), snap.self.max_hp - snap.self.hp) }
end

return M
