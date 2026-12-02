local data     = require("brain.data.combat")
local magic    = require("brain.data.spells")
local combat   = require("brain.policies.combat")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local value    = require("brain.policies.value")

local M = {}

local OFFENSE = { ATTACK = true, AREA = true }

local function copy(source, changes)
    local result = {}
    for key, entry in pairs(source) do
        result[key] = entry
    end
    for key, entry in pairs(changes or {}) do
        result[key] = entry
    end
    return result
end

local function amount(field, me)
    if type(field) == "function" then
        return field(me)
    end
    return field or 0
end

-- The skills whose worth follows the bar they are cast with and that wait out a delay after it: a spell that spends all
-- the mana for damage made of it (헬파이어, 삼매진화, 지폭지술) and a heal made of the mana it is cast with (백호의희원,
-- 백호의희원'첨). Told from the data, not from their names.
local function bound(snap)
    local found = {}
    for _, learned in ipairs(snap.spells or {}) do
        local data = magic.spells[learned.name]
        local kind = nil
        if data ~= nil and OFFENSE[data.role] and data.drain == true then
            kind = "STRIKE"
        elseif data ~= nil and data.role == "HEAL" and data.self == false and type(data.hp) == "function" then
            kind = "MEND"
        end
        if kind ~= nil then
            table.insert(found, {
                name = learned.name,
                data = data,
                kind = kind,
                left = math.max(0, (snap.buff_left or {})[learned.name] or 0),
            })
        end
    end
    table.sort(found, function(left, right)
        return left.left < right.left or (left.left == right.left and left.name < right.name)
    end)
    return found
end

local function sighted(snap, mob)
    return mob.x ~= nil and math.abs(mob.x - snap.world.x) <= data.sight.x and math.abs(mob.y - snap.world.y) <= data.sight.y
end

-- A spell cast with a bar lands on the mob in sight it does most for, with the mobs its area reaches, each up to the hp
-- it has left, as the fight counts the damage that lands (battle).
local function struck(snap, skill, bar)
    local filled = copy(snap, { self = copy(snap.self, { mp = bar }) })
    local best   = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        local close = skill.data.type == "NORMAL" and skill.data.sight ~= true
        local near  = mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1
        if (mob.hp or 0) > 0 and sighted(snap, mob) and (close == false or near) then
            local total = 0
            local hits  = { mob }
            for _, other in ipairs(skill.data.role == "AREA" and combat.caught(snap, mob, skill.data) or {}) do
                table.insert(hits, other)
            end
            for _, hit in ipairs(hits) do
                for _, choice in ipairs(combat.options(filled, hit).offense) do
                    if choice.name == skill.name and (hit.hp or 0) > 0 then
                        total = total + math.min(choice.damage, hit.hp * (hit.ratio or 1)) * combat.gain(hit, snap) / hit.hp
                    end
                end
            end
            best = math.max(best, total)
        end
    end
    return best
end

local function cast_at(snap, skill, bar)
    local filled  = copy(snap, { self = copy(snap.self, { mp = bar }) })
    local options = combat.options(filled, {})
    local listed  = skill.kind == "STRIKE" and options.offense or skill.data.group == true and options.group or options.heal
    for _, choice in ipairs(listed) do
        if choice.name == skill.name then
            return choice
        end
    end
    return nil
end

-- A heal cast with a bar does what my heals count it to do (aid.mends) for the crewmate it does most for, or for all
-- it reaches if it heals the crew, after the wait given.
local function mended(snap, query, skill, bar, wait)
    local heal = cast_at(snap, skill, bar)
    if heal == nil or heal.hp <= 0 then
        return 0
    end
    local aid   = require("brain.tasks.aid")
    local best  = 0
    local total = 0
    for _, member in ipairs(party.members(snap)) do
        local worth = aid.mends(snap, query, member, wait, heal, skill.data.group == true)
        best        = math.max(best, worth)
        total       = total + worth
    end
    return math.max(0, skill.data.group == true and total or best)
end

local function worth_of(snap, query, skill, bar, wait)
    if bar <= 0 then
        return 0
    end
    return skill.kind == "STRIKE" and struck(snap, skill, bar) or mended(snap, query, skill, bar, wait)
end

local function spent(snap, skill, bar)
    local filled = copy(snap.self, { mp = bar, max_mp = snap.self.max_mp, crew = combat.reached(snap) })
    return math.min(bar, amount(skill.data.mp, filled))
end

local quenched = setmetatable({}, { __mode = "k" })

local function quench(snap, query, tolled)
    local charging = combat.buffs(snap).charge
    local charger  = recovery.spells(snap).charge
    local mp       = snap.self.mp or 0
    local top      = snap.self.max_mp or 0
    local skills   = bound(snap)
    if charging == nil or charger == nil or charging.chance <= 0 or mp < charger.mp or mp >= top or #skills == 0 then
        return nil
    end
    local cast  = combat.cast(snap)
    local land  = cast / charging.chance
    local full  = top
    local now   = mp
    local gain  = 0
    local first = nil
    for _, skill in ipairs(skills) do
        local miss  = (1 - charging.chance) ^ (skill.left / cast)
        local after = worth_of(snap, query, skill, full, math.max(skill.left, land))
        gain        = gain + miss * (after - worth_of(snap, query, skill, now, skill.left))
        if first == nil then
            local choice = cast_at(snap, skill, full)
            local wait   = (choice ~= nil and choice.delay or 0) * 1000
            first        = {
                miss = miss,
                shift = after * math.max(0, land - skill.left) / math.max(wait, land + cast),
                left = now - spent(snap, skill, now)
            }
        end
        full = full - spent(snap, skill, full)
        now  = now - spent(snap, skill, now)
    end
    local worth = value.baseline(snap, query)
    local regen = party.regained(snap, query)
    local toll  = tolled and math.max(0, snap.self.hp - recovery.charged(snap)) or 0
    local price = regen > 0 and toll / regen * worth.value or 0
    local time  = value.cost(snap, query, { kind = ACTION.CAST, slot = charger.slot }, worth, cast)
    local spill = math.max(0, first.left - charger.mp) * (price + time / charging.chance) / top
    return charging.chance * (gain - first.miss * (price + first.shift + spill)) - first.miss * time
end


-- What a 공력증강 is worth now for the skills that wait on the bar (thirst, user 11-18): each gains what a full bar does
-- over the bar I have, cast in turn with what the one before leaves. A point of the bar is worth that gain only as far
-- as the charge may not land before the delay ends: with time left the charge can be cast later at the same cost, so
-- only the odds that every try until then fails (q) make it worth casting now. The charge costs its time, the hp it
-- takes, priced at the time my hp takes to come back (party.regained), and the delay it puts on the first of them
-- when it lands after the delay ends. What the first of them would leave of the bar I have, cast now, is lost to the
-- charge, and a charge from an empty bar makes it again at the charge's cost a point (the mana part of thirst, brought
-- forward); a spell that spends all the mana leaves none, its bar counted in what it does now. Counted free, poets
-- charged from a tenth of the bar with no heal ready after, and paid the hp for it (offline 120953, profile wrpp 37 ->
-- 54 charges). Nothing for a full bar, a bar short of the charge's own mana, or where the charge leaves me under the
-- blows (recovery.exposed).
-- The longer delay a fuller bar puts on 백호의희원 is no cost here: the heals a shorter one would make meanwhile need the
-- mana a fuller bar holds, and priced at the channel's pace with no bar behind them, they cancelled the whole gain of a
-- full bar, so poets cast 백호의희원 from a tenth of the bar and less (offline wrpp seed 0, run 20261118-152205; online
-- 20261118-145646). What they were set against, a 검황 striking half as often for heals it saw far off (offline 113058),
-- was its strike staking a death the blows put on it whether or not it struck (battle delay).
-- Whatever a charge is cast for, it stakes the death the blows after it bring me before a guard takes (recovery.cornered): left out of a
-- refill, a 진선 under its guard with sixteen 흉노 about it charged from 1% of its bar with 0.6s of the guard left,
-- tried its guard twice as it ran out and died (online 20261202-145519, 308.3-315.6s).
local function staked(snap, query)
    return recovery.cornered(snap, query) * party.death(snap, query, snap, value.baseline(snap, query))
end

function M.charge(snap, query)
    if quenched[snap] == nil then
        local worth    = quench(snap, query, true)
        quenched[snap] = worth ~= nil and worth - staked(snap, query) or false
    end
    return quenched[snap] or nil
end

-- What the heal a full bar casts does for the crewmate it does most for, cast once the charge has landed (aid.mends):
-- the cast I make now with the bar I have is the next one of that heal put off by the charge's time, so the charge is
-- worth that heal against the one my bar still affords. Worth the skills that wait on the bar alone (quench), a 진선
-- under 30,000 mana cast 신령의기원 4.5 times and 생명의기원 0.6 times, 10,000 and 5,000 hp where its 봉황의기원 is
-- 30,000, for 3.3s at the median before its 공력증강 landed, 222 times in twelve 8-minute seeds, and its 검성 fled 5 of
-- the 9 times it did with both of its 진선 so (offline profile w4pp, runs 20261125-143554 and 20261125-154947).
-- Only a bar that no longer holds that heal gains it: one that still does casts it now.
local function fresh(snap, query, need)
    local charging = combat.buffs(snap).charge
    local charger  = recovery.spells(snap).charge
    if charging == nil or charger == nil or charging.chance <= 0 or (snap.self.mp or 0) < charger.mp or (snap.self.mp or 0) >= need.mp then
        return nil
    end
    local aid  = require("brain.tasks.aid")
    local land = combat.cast(snap) / charging.chance
    local best = 0
    for _, member in ipairs(party.members(snap)) do
        best = math.max(best, aid.mends(snap, query, member, land, need, false))
    end
    return best
end

-- A bar emptied, short of the strongest heal of a set cost a full bar casts on a crewmate, is charged for those skills
-- as charge weighs it but for the hp the charge takes, which is not priced by the time it takes to come back: with
-- every poet of the crew dry that time had no end, three 진선 at 3,000-30,000 mana, no mob beside them, priced a charge
-- 260,000 below nothing and healed their dying 검황 1,000 at a time for 15s (online 20261121-030327, 03:08:35-50; user
-- 11-21: a bar emptied by 백호의희원 is charged at once). Where a blow after it could end me it is not cast, as before.
function M.refill(snap, query)
    local filled = copy(snap, { self = copy(snap.self, { mp = snap.self.max_mp }) })
    local need   = nil
    for _, choice in ipairs(combat.options(filled, {}).heal) do
        local data = magic.spells[choice.name]
        if choice.others and choice.hp > 0 and data ~= nil and type(data.mp) ~= "function" and (need == nil or choice.hp > need.hp) then
            need = choice
        end
    end
    if need == nil or recovery.free(snap) >= need.mp then
        return nil
    end
    local skills = quench(snap, query, false)
    local plain  = fresh(snap, query, need)
    if skills == nil and plain == nil then
        return nil
    end
    return (skills or 0) + (plain or 0) - staked(snap, query)
end

local priced = setmetatable({}, { __mode = "k" })

-- What a point of mana a 공력증강 brings costs: its cast, tried until it lands, and the hp it takes, priced at the time
-- my hp takes to come back (party.regained). The mana my cheapest heal spends bringing that hp back, cast from the bar
-- the charge fills, is none it brings: counted in, a 99 poet at 96% of its bar and 44% of its hp charged for 300 mana
-- down to 100 hp with seventeen mobs on the floor, ate a 웅담 and healed itself for 300 (online 20261122-215424,
-- 21:57:03).
-- The charge also stakes the death a blow after it could bring me (recovery.exposure), as a pour does: priced without
-- it, a 진선 under its guard with four 흉노 beside it charged from 90% of its bar as the guard ran out, twice, and died
-- (online 20261202-142509, 463.7-470.7s).
function M.price(snap, query)
    if priced[snap] ~= nil then
        return priced[snap]
    end
    local charger = recovery.spells(snap).charge
    local charge  = combat.buffs(snap).charge
    if charger == nil or charge == nil or charge.chance <= 0 or combat.can_cast(snap) == false or (snap.self.mp or 0) < charger.mp then
        priced[snap] = math.huge
        return math.huge
    end
    local worth = value.baseline(snap, query)
    local regen = party.regained(snap, query)
    local toll  = math.max(0, snap.self.hp - recovery.charged(snap))
    local full  = copy(snap, { self = copy(snap.self, { mp = snap.self.max_mp }) })
    local each  = math.huge
    for _, heal in ipairs(combat.options(full, {}).heal) do
        if heal.hp > 0 then
            each = math.min(each, heal.mp / heal.hp)
        end
    end
    local gain   = (snap.self.max_mp or 0) - (snap.self.mp or 0) - (each < math.huge and toll * each or 0)
    local cost   = combat.cast(snap) / 1000 * worth.value / charge.chance + (toll <= 0 and 0 or regen > 0 and toll / regen * worth.value or math.huge) +
        recovery.exposure(snap, query) * party.death(snap, query, snap, worth)
    priced[snap] = gain > 0 and cost / gain or math.huge
    return priced[snap]
end

return M
