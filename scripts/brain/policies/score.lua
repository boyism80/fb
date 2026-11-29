local combat   = require("brain.data.combat")
local items    = require("brain.data.items")
local magic    = require("brain.data.spells")
local teleport = require("brain.data.teleport")
local bag      = require("brain.policies.bag")
local fight    = require("brain.policies.combat")
local recovery = require("brain.policies.recovery")

local M = {}

local NEUTRAL = { defense = 0, ward = 0, resists = {}, size = "SMALL" }

-- A spell the server makes wait between casts (delay, in seconds) is cast once a wait however fast the bot casts:
-- paced at the cast alone, 백호의희원's 1.5M every 36s came out 4.5M a second, a crew of two 진인 healed its 검황 at
-- 9M a second, and every swing beside them threw heals away (brain unit probe, 3rd promotion crew at 흉노족5).
local function sustained(choice, field, regen, rate, recovered)
    if choice == nil or choice[field] <= 0 then
        return 0
    end
    if (choice.delay or 0) > 0 then
        rate = math.min(rate, 1 / choice.delay)
    end
    local paced = choice[field] * rate
    local spend = -(choice.hp or 0)
    if spend > 0 and field == "damage" then
        paced = math.min(paced, choice[field] * (recovered or 0) / spend)
    end
    if choice.mp <= 0 then
        return paced
    end
    return math.min(paced, choice[field] * regen / choice.mp)
end

-- The heal a bot keeps up is its quickest one, waits counted: its biggest is cast once a wait and may heal the less.
local function fastest(choices, regen, rate, accept)
    local best = 0
    for _, choice in ipairs(choices) do
        if accept(choice) then
            best = math.max(best, sustained(choice, "hp", regen, rate))
        end
    end
    return best
end

-- The heals a poet keeps up on its crew are its quickest heal with no wait between casts, cast every cast, and each heal
-- with a wait cast once the wait is over in the place of one of those casts, at the pace its wait allows: with
-- 공력증강 refilling the mana, a heal with a wait comes back each time it is ready (user 11-20). Kept up by its quickest
-- heal alone, three 진인 healed their 검황 90k a second by 신령의기원 and none of their 백호의희원, a fight with one
-- 흉노평민 came out 165s long, and the 검황 fled its first fight on every seed (offline profile wppp, run
-- 20261119-180713).
local function mixed(choices, field, regen, rate, recovered)
    local best = 0
    for _, choice in ipairs(choices) do
        if (choice.delay or 0) <= 0 then
            best = math.max(best, sustained(choice, field, regen, rate, recovered))
        end
    end
    local each  = best / rate
    local total = best
    for _, choice in ipairs(choices) do
        if (choice.delay or 0) > 0 then
            total = total + math.max(0, sustained(choice, field, regen, rate, recovered) -
                each * math.min(rate, 1 / choice.delay))
        end
    end
    return total
end

local function kept_up(choices, regen, rate)
    local others = {}
    for _, choice in ipairs(choices) do
        if choice.others then
            table.insert(others, choice)
        end
    end
    return mixed(others, "hp", regen, rate)
end

local function affordable(choice, mp)
    if choice == nil then
        return 0
    end
    return choice.mp > 0 and choice.hp * (mp // choice.mp) or math.huge
end

local function strongest(choices, field, accept)
    local found = nil
    for _, choice in ipairs(choices) do
        if accept(choice) and (found == nil or choice[field] > found[field]) then
            found = choice
        end
    end
    return found
end

local function supplies(snap)
    local result = { hp = 0, mp = 0, money = snap.self.money or 0 }
    for name, count in pairs(bag.usable(snap)) do
        local effect = items[name]
        if effect ~= nil then
            local hp = effect.hp_full and snap.self.max_hp or
                (effect.hp_ratio or 0) * snap.self.max_hp + (effect.hp or 0)
            local mp = effect.mp_full and (snap.self.max_mp or 0) or
                (effect.mp_ratio or 0) * (snap.self.max_mp or 0) + (effect.mp or 0)
            result.hp = result.hp + math.max(0, hp) * count
            result.mp = result.mp + math.max(0, mp) * count
        end
    end
    return result
end

local function mobility(snap)
    local held  = {}
    local found = {}
    for _, spell in ipairs(snap.spells or {}) do
        held[spell.name] = true
    end
    for _, item in ipairs(snap.bag.items) do
        held[item.name] = true
    end
    for _, means in ipairs(teleport.spells) do
        if held[means.name] then
            table.insert(found, means.name)
        end
    end
    for _, means in ipairs(teleport.items) do
        if held[means.name] then
            table.insert(found, means.name)
        end
    end
    return found
end

local recovers = setmetatable({}, { __mode = "k" })
local WEARABLE = { WEAPON = true, ARMOR = true, HELMET = true, RING = true, SHIELD = true, AUXILIARY = true }

function M.recovered(snap, query)
    local death = snap.record ~= nil and snap.record.death or nil
    if death == nil or (death.left or 0) <= 0 then
        return snap
    end
    if recovers[snap] ~= nil then
        return recovers[snap]
    end
    local counts = {}
    local items  = {}
    for _, item in ipairs(snap.bag.items) do
        counts[item.name] = (counts[item.name] or 0) + item.count
        table.insert(items, item)
    end
    for name, count in pairs(death.items or {}) do
        local lacking = count - (counts[name] or 0)
        if lacking > 0 then
            table.insert(items, { name = name, count = lacking })
        end
    end
    local self = {}
    for key, entry in pairs(snap.self) do
        self[key] = entry
    end
    self.money = math.max(snap.self.money or 0, death.money or 0)
    local held = {}
    for key, entry in pairs(snap.bag) do
        held[key] = entry
    end
    held.items = items
    local worn = {}
    local used = {}
    for _, slot in ipairs(snap.gear or {}) do
        table.insert(worn, slot)
        used[slot.type] = true
    end
    for name in pairs(death.items or {}) do
        local model = query ~= nil and query.item(name) or nil
        local kind  = model ~= nil and model.type or nil
        if kind ~= nil and WEARABLE[kind] and used[kind] == nil and (counts[name] or 0) == 0 then
            table.insert(worn, { type = kind, names = { name } })
            used[kind] = true
        end
    end
    local result = setmetatable({ self = self, bag = held, gear = worn }, { __index = snap })
    recovers[snap] = result
    return result
end

local trimmed = setmetatable({}, { __mode = "k" })

-- Asked dry, a plan keeps only the self buffs the bot's own mana income pays for, cheapest first: counted kept up with
-- no mana at all, a dry plan was as good as a refilled one and no mana potion ever paid for a buff. Only a plan asked
-- dry drops them: rested as it stands, a bot that could buy no mana dropped the buff it was weighing and never cast it
-- (brain unit test, pure state 18).
local function kept(snap)
    local income  = recovery.rates(snap).mp
    local dropped = {}
    local paid    = 0
    for _, entry in ipairs(recovery.upkeeps(snap)) do
        if paid + entry.cost <= income then
            paid = paid + entry.cost
        else
            table.insert(dropped, entry.name)
        end
    end
    if #dropped == 0 or snap.spells == nil then
        return snap.spells
    end
    local key    = table.concat(dropped, ",")
    local byself = trimmed[snap.spells]
    if byself == nil then
        byself = {}
        trimmed[snap.spells] = byself
    end
    if byself[key] == nil then
        local skip  = {}
        local found = {}
        for _, name in ipairs(dropped) do
            skip[name] = true
        end
        for _, spell in ipairs(snap.spells) do
            if skip[spell.name] == nil then
                table.insert(found, spell)
            end
        end
        byself[key] = found
    end
    return byself[key]
end

local builds  = setmetatable({}, { __mode = "k" })
local resteds = setmetatable({}, { __mode = "k" })
local NOTHING = {}

local function build(snap)
    local found = builds[snap]
    if found == nil then
        found = { phydef = snap.self.phydef or 0, hit = snap.self.hit or 0, dam = snap.self.dam or 0, wards = {} }
        for _, name in ipairs(snap.buffs or NOTHING) do
            local data   = magic.spells[name]
            local stats  = data ~= nil and data.delay == nil and data.stats or NOTHING
            found.phydef = found.phydef - (stats.buff_phydef or 0)
            found.hit    = found.hit - (stats.buff_hit or 0)
            found.dam    = found.dam - (stats.buff_dam or 0)
        end
        for name in pairs(fight.kept(snap)) do
            table.insert(found.wards, name)
        end
        table.sort(found.wards)
        for _, name in ipairs(found.wards) do
            local stats  = magic.spells[name].stats or NOTHING
            found.phydef = found.phydef + (stats.buff_phydef or 0)
            found.hit    = found.hit + (stats.buff_hit or 0)
            found.dam    = found.dam + (stats.buff_dam or 0)
        end
        builds[snap] = found
    end
    return found
end

-- Rested is the bot as a plan has it, and a plan is made for what the bot keeps up, not for what is on it this moment
-- (user 11-29: a buff of one second is cast every second, and nothing is planned anew each time it goes on or off).
-- So nothing running now is in it: no reuse wait, no time left on a buff, and of the buffs on it only the wards its
-- crew keeps up (combat.kept), on whether they are this moment or not; its defence, hit and damage are its build's
-- with those wards, and the fight model adds its own buffs back from its spells (combat.buffs).
-- Kept in it, a ground swept while the poets' 백호의희원 were on their delays barred 1576 for good, for the sweeps are
-- kept by the crew's builds and not by their waits, and a crew of four stood on an emptied 1575 for 250s (offline
-- wrpp seed 2, 20261118-110556). Read as told that moment, the numbers were ten off for up to 1.8s each time a 무장
-- ended, as the server tells the end before its script gives the defence back: the builds moved with them and each of
-- the crew ranked its grounds and planned anew inside a decision of 2.6-6.1s (online 20261129-061400, 06:21:10 and
-- 06:24:13-16, and 20261128-234648, 23:50:59-23:51:09). With the 차폐, 금강불체 and aura marks of the moment on its
-- list, the floors were weighed anew 3,121 times in a run for the lists those made (online 20261129-075652). A poet's
-- aura is counted off: it was on the 검성 3-5% of its time on the floors (online 20261129-061400, -071621, -075652).
function M.rested(snap, mode)
    local views = resteds[snap]
    if views == nil then
        views         = {}
        resteds[snap] = views
    end
    local found = views[mode or false]
    if found == nil then
        local state          = mode or recovery.reserve(snap)
        local mp             = state == "REFILL" and recovery.ceiling(snap) or 0
        local made           = build(snap)
        local full           = setmetatable({
            hp     = snap.self.max_hp,
            mp     = mp,
            phydef = made.phydef,
            hit    = made.hit,
            dam    = made.dam,
        }, { __index = snap.self })
        local spells         = mode == "DRY" and kept(snap) or snap.spells
        found                = setmetatable({
            self = full,
            mode = state,
            spells = spells,
            buffs = made.wards,
            buff_left = NOTHING,
        }, { __index = snap })
        views[mode or false] = found
    end
    return found
end

local signatures = setmetatable({}, { __mode = "k" })

local compute_signature = nil

function M.signature(snap, mode)
    local known = signatures[snap]
    if known == nil then
        known = {}
        signatures[snap] = known
    end
    local key   = mode or false
    local found = known[key]
    if found == nil then
        found = compute_signature(snap, mode)
        known[key] = found
    end
    return found
end

-- A build is told by what changes with an event alone: the level, the bars, the gear, the spells, the wards the crew
-- keeps on it and its mana supply. The defence, hit and damage told this moment are no part of it (rested).
compute_signature = function(snap, mode)
    local gear = {}
    for _, slot in ipairs(snap.gear) do
        table.insert(gear, table.concat(slot.names, "+"))
    end
    local spells = {}
    for _, spell in ipairs(snap.spells or {}) do
        table.insert(spells, spell.name)
    end
    local wards = {}
    for name in pairs(fight.kept(snap)) do
        table.insert(wards, name)
    end
    table.sort(wards)
    return table.concat({ snap.self.level, snap.self.max_hp, snap.self.max_mp or 0, table.concat(gear, ","),
        table.concat(spells, ","), table.concat(wards, ","), mode or recovery.reserve(snap) }, "|")
end

function M.capability(snap, query, extra)
    local options   = fight.options(snap, NEUTRAL)
    local refill    = recovery.rates(snap)
    local regen     = refill.mp
    local recovered = refill.hp
    local rate      = 1000 / fight.cast(snap)
    local swing     = fight.strike(snap, query, NEUTRAL, nil, nil, extra)
    local melee     = swing * 1000 / combat.swing
    local single    = strongest(options.offense, "damage", function(choice)
        return magic.spells[choice.name].role == "ATTACK" and magic.spells[choice.name].drain ~= true
    end)
    local area      = 0
    for _, choice in ipairs(options.offense) do
        if magic.spells[choice.name].role == "AREA" then
            area = math.max(area, sustained(choice, "damage", regen, rate, recovered))
        end
    end
    local mends = { table.unpack(options.heal) }
    for _, choice in ipairs(options.group) do
        table.insert(mends, choice)
    end
    local others = strongest(mends, "hp", function(choice)
        return choice.others
    end)
    local opener = strongest(options.strike, "damage", function()
        return true
    end)
    local nuke   = single ~= nil and single.mp > 0 and math.floor((snap.self.mp or 0) / single.mp) * single.damage or
        0
    local guard  = fight.mitigate(100, snap.self.phydef or 0, 0) / 100

    return {
        dps      = {
            single = melee + sustained(single, "damage", regen, rate, recovered),
            area   = area,
            melee  = melee,
        },
        burst    = math.max(opener ~= nil and opener.damage or 0, nuke),
        blow     = {
            adjacent = math.max(swing, opener ~= nil and opener.damage or 0),
            ranged   = single ~= nil and single.damage or 0,
            mana     = single ~= nil and single.mp or 0,
            strike   = opener ~= nil and opener.damage or 0,
            heal     = others ~= nil and others.hp or 0,
        },
        ehp      = snap.self.hp / guard,
        hps      = {
            self   = fastest(options.heal, regen, rate, function() return true end),
            others = kept_up(mends, regen, rate),
            stock  = affordable(others, snap.self.mp or 0),
        },
        supply   = supplies(snap),
        refill   = refill,
        mobility = mobility(snap),
    }
end


-- What a bot deals a mob a second at its attacks kept up: its swing, and its strikes and attack spells mixed as its
-- heals are (kept_up), its strongest with no wait cast every cast and each with a wait cast once the wait is over in
-- the place of one of those casts, each paced by what it spends against what comes back, mana by regen, 공력증강 and
-- doses, hp by its own recovery and the heals it is given. Told by the sustained spell alone (capability), a 진인 at
-- 2085 a second outdid a 검황 at 1869, whose 백호참 was not in it; kept up, a 검황 deals about 15만 by 백호참, a 귀검
-- 13만 by 백호검무, a 현인 45만 by 헬파이어 and a 진인 1,600 by 화염주 (offline profiles wrpp and wmpp, run
-- 20261120-141311). Kept up by its one strongest attack, a 현인 counted nothing of what it casts while 헬파이어 waits
-- (user 11-21).
function M.expected(snap, query, mob, healed)
    local options = fight.options(snap, mob)
    local refill  = recovery.rates(snap)
    local mana    = refill.mp + recovery.refilling(snap, "mp")
    local blood   = refill.hp + recovery.refilling(snap, "hp") + (healed or 0)
    local attacks = {}
    for _, choice in ipairs(options.strike) do
        table.insert(attacks,
            { damage = choice.damage, hp = -(choice.hp or 0), mp = choice.mp or 0, delay = choice.delay })
    end
    for _, choice in ipairs(options.offense) do
        local role = magic.spells[choice.name].role
        if role == "ATTACK" or role == "AREA" then
            table.insert(attacks, choice)
        end
    end
    return fight.strike(snap, query, mob) * 1000 / combat.swing +
        mixed(attacks, "damage", mana, 1000 / fight.cast(snap), blood)
end

-- A bot fights from a mob's side when nothing it does from afar outdoes its blow there, a heal on a crewmate counted
-- by the hp it gives. Told by the attack spell alone, a poet whose swing outdid its 화염주 was one that stays beside
-- its mob: its swing at 330 and the spell at 320, a level 9x poet held where the skeleton on it struck and swung,
-- struck 724s over three 15-minute seeds (offline WA+PO 흉가, run 20:18). What it keeps up counts as its one blow
-- does, and it is told rested, as its kind does not turn with its hp: by the one blow, a level 14 warrior, its swing
-- at 14 and 금강퇴 at 120, was no striker, and stepping off their mobs nine such warriors killed 4,974 for 5,861; a
-- level 99 rogue was one only while its hp kept 필살검무 above its spell and killed 724 for 1,292 (offline solos,
-- runs 21:06 and 19:16).
function M.melee(snap, query)
    local strong = M.capability(M.rested(snap), query)
    local blow   = strong.blow
    local afar   = strong.dps.single - strong.dps.melee
    return blow.adjacent >= math.max(blow.ranged, blow.heal) or strong.dps.melee >= math.max(afar, strong.hps.others)
end

-- A crewmate that heals the others is one whose heals on them outdo its own damage, told rested as its kind does not
-- turn with its hp. Told by any heal for the others, a rogue that healed 457 a second and dealt 9,551 counted as one,
-- left the prey it would walk to alone and stood four tiles behind its warrior for 28s (online trio 113100, 흑해골굴2).
function M.healer(snap, query)
    local strong = M.capability(M.rested(snap), query)
    return strong.hps.others > strong.dps.single
end

return M
