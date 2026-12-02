local data     = require("brain.data.combat")
local hunting  = require("brain.data.hunting")
local magic    = require("brain.data.spells")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local escort   = require("brain.policies.escort")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local score    = require("brain.policies.score")
local value    = require("brain.policies.value")
local rest     = require("brain.tasks.rest")

local M = {}

local plans = setmetatable({}, { __mode = "k" })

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

function M.risk(snap, member, current)
    local blows = combat.pressure(snap, member, 2 * combat.cast(snap))
    return blows > 0 and math.exp(-current / blows) or 0
end

local function volley(snap, member)
    local attackers = {}
    for _, mob in ipairs(member.world.map == snap.world.map and member.world.x ~= nil and snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - member.world.x) + math.abs(mob.y - member.world.y) == 1 then
            table.insert(attackers, { mob = mob, count = 1 })
        end
    end
    return #attackers > 0 and combat.imminent(member, attackers) or 0
end

-- A crewmate in sight has the lower of the bar over its head and the hp it posts of itself: the server sends no bar
-- for hp a spell spends, and read from the bar alone a mage that 공력증강 left at 100 looked whole to its poet, which
-- healed only the warrior for 17s until the mage died (online WA+PO+MA 150824, 15:12:10-27). The posted hp in turn
-- lags a blow the bar already shows. The bar is the whole percent below the hp, so a posted hp inside it is the hp:
-- read at the bottom of its percent, a 검황 one hp short of its 1,401,200 looked 14k short, and three poets cast
-- 백호의희원 into the gap by the entrance (offline profile wppp seed 1, 62.55s, run 20261119-190721).
local function landed(snap, member, ally)
    local since = member.hp_at or member.now or 0
    local function counted(entry)
        return entry ~= nil and entry.at > since and entry.by ~= member.self.name and (entry.oid == 0 or entry.oid == ally.oid)
    end
    local function sum(list)
        local total = 0
        for _, entry in ipairs(list or {}) do
            if counted(entry) then
                total = total + entry.hp
            end
        end
        return total
    end
    local total = sum(snap.record.memory.mended)
    for _, other in ipairs(party.members(snap)) do
        total = total + sum(other.mended)
    end
    return total
end

local function standing(snap, member, ally)
    local max = member.self.max_hp or 0
    local bar = ally ~= nil and ally.percent ~= nil and max * ally.percent / 100 or nil
    if bar == nil then
        return member.self.hp or 0
    end
    local posted = member.self.hp ~= nil and math.min(max, member.self.hp + landed(snap, member, ally)) or bar
    return posted < max * (ally.percent + 1) / 100 and posted or bar
end

-- The bar a crewmate in sight may fall to before its blows say more than my last decision weighed (alert.watch): its hp
-- less the worst its mobs beside it deal within a cast, in whole percent; one I cannot see or read alarms at any loss.
function M.floor(snap, query, member)
    local ally = member ~= nil and member.self.ghost == false and query ~= nil and query.ally ~= nil and query.ally(member.self.name) or nil
    local max  = member ~= nil and member.self.max_hp or 0
    if ally == nil or max <= 0 then
        return 100
    end
    return math.floor(100 * math.max(0, standing(snap, member, ally) - volley(snap, member)) / max)
end

-- A heal with a delay of its own (백호의희원) heals once a delay, and what of it spills past the deficit holds that
-- delay for nothing: the share of the delay it holds would heal what my crew needs of me meanwhile (escort.demand),
-- at most the heal's own pace, so each hp spilled loses that share of an hp healed. Uncounted, a 진인 healed a 검황
-- that lacked a third of a heal and held its next heal for the rest (online 061445: 37% of the heals on the 검황
-- spilled). Hp healed as fuel is what the spill loses; healed at its price to get back, the spill is counted already
-- (recovery.useful).
local function wasting(snap, query, heal, pooled)
    local amount = heal.hp * (pooled and combat.reached(snap) or 1)
    if (heal.delay or 0) <= 0 or amount <= 0 then
        return 0
    end
    return math.min(1, escort.demand(snap, query, snap, party.members(snap)) * heal.delay / amount)
end

-- The rest of the crew's heals on a crewmate besides mine, its own heal on itself and the server's own recovery: what
-- it posts it is healed by counts my heal among them. Left without its own heal, a poet that heals itself was a
-- rogue's to heal alone, and the rogue cast 천공의기원 on it 108 times in a run (offline profile trio seed 0, run
-- 20261119-190721; user 11-20: a heal next to nothing beside the main healer is never worth its cast).
local function others_on(snap, query, member)
    local mine = score.capability(snap, query).hps.others
    return math.max(0, (member.healed or 0) - mine) + score.capability(member, query).hps.self + recovery.natural(member)
end

-- A crewmate, or I, falls short when the mobs on it drain more hp before it ends them itself than it can spare above
-- two of their volleys, and then does not live through the fight, so each hp of that shortfall a heal restores or a
-- held mob spares is worth its share of that death, as the death within two volleys is (rest.mend). Weighed by those two
-- casts alone, a warrior at 1,933 hp with no mana for 건곤대나이 under weak blows looked safe, its mage poisoned twenty
-- mobs in 11s instead of healing it, and both left (online WA+MA 160559, 16:14:09-20; user 11-15: keep the crew alive
-- first, the poison can wait).
-- The drain is what the blows take past the heals the rest of the crew and its own recovery give it meanwhile
-- (others_on): drained by the blows alone, a rogue at a third of its bar under its poets' heals looked to its 검황
-- as falling, and the 검황 drew one mob after another off it with 유인 (offline wrpp 184458).
local function leaving(snap, query, member, current, worth)
    local peril = member == snap and party.peril(snap, query) or member.peril
    if type(peril) ~= "table" or (peril.drain or 0) <= 0 or (peril.hp or 0) <= 0 then
        return nil
    end
    local clear = peril.hp / math.max(peril.dps or 0, 1e-9)
    local short = (peril.drain - others_on(snap, query, member)) * clear - (current - 2 * volley(snap, member))
    if short <= 0 then
        return nil
    end
    return {
        short  = short,
        clear  = clear,
        drains = peril.drains or {},
        cost   = party.death(snap, query, member, worth),
    }
end

local function applied(snap, oid)
    local names  = combat.marks(snap, oid)
    local memory = snap.record.memory.battle
    if memory ~= nil and memory.oid == oid and memory.map == snap.world.map then
        for name, at in pairs(memory.applied or {}) do
            if combat.lasting(name, at, snap.now) then
                names[name] = true
            end
        end
    end
    for _, profile in ipairs(snap.party or {}) do
        local shared = profile.battle
        if type(shared) == "table" and shared.oid == oid and shared.map == snap.world.map then
            for name, at in pairs(shared.applied or {}) do
                if combat.lasting(name, at, snap.now) then
                    names[name] = true
                end
            end
        end
    end
    return names
end

-- The hp a crewmate's strikes make of a heal, against the mob as it stands with the debuffs it bears: counted with
-- every debuff the striker knows as if it were on the mob, a heal for 백호참 was worth as much before the poet's
-- 혼마술 as after it, and the heal came first (user 11-20: 혼마술 before a heal for the strike, as it almost doubles it).
local function fuel_of(snap, member, target)
    return target ~= nil and value.convertible(member, copy(target, { applied = applied(snap, target.oid) })) or 0
end

local names = nil

-- A striker between fights burns its hp on the next mob the crew hunts, the nearest of them in sight or else the
-- first the plan names, so its bar is damage then as in a fight and is kept full, the rest of the crew only above what
-- would end them (user 11-28: the striker's hp is always damage). Priced as hp alone once its fight was over, a 검황
-- at 18% of its bar was worth 8 a point of a heal, and its poet healed the other poet at 48% instead (offline profile
-- w4pp seed 9, 246.3s, run 20261128-093427).
local function quarry(snap, query, member)
    if names == nil then
        names = {}
        for _, mob in pairs(hunting.mobs) do
            names[mob.name] = names[mob.name] or mob
        end
    end
    local plan   = party.plan(snap, query)
    local hunted = {}
    local first  = nil
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        for _, name in ipairs(floor.targets or {}) do
            hunted[name] = hunted[name] or floor.map == snap.world.map
            first        = first or names[name]
        end
    end
    local found, apart = nil, math.huge
    for _, mob in ipairs(member.world.x ~= nil and snap.world.mobs or {}) do
        local steps = mob.x ~= nil and math.abs(mob.x - member.world.x) + math.abs(mob.y - member.world.y) or math.huge
        if hunted[mob.name] == true and steps < apart then
            found, apart = mob, steps
        end
    end
    return found or first
end

local function mending(snap, query, mob, worth, member)
    local mana  = value.spend(snap, query, mob)
    local price = nil
    for _, heal in ipairs(combat.options(snap, {}).heal) do
        if heal.others and heal.hp > 0 then
            local each = ((heal.mp or 0) * mana + combat.cast(snap) / 1000 * worth.value) / heal.hp
            price      = price == nil and each or math.min(price, each)
        end
    end
    return math.min(price or math.huge, value.vigor(member, query, worth, mana))
end

-- The blows a mob lands on my crewmates in the time a cast of mine takes off its life are hp I spare them, worth what a
-- heal of that hp would be to them (rest.mend; user 11-20: ending the mob on a crewmate saves it as a heal does, and a
-- heal next to nothing beside the main healer loses to the strike). Unweighed, a rogue beside its poet cast
-- 천공의기원 442 times in a run, 200 hp a cast on a warrior two volleys from nothing (offline profile trio seed 0, run
-- 20261119-190721).
-- The blows spared are the last of the mob's life, seconds before it ends as it stands (ending): all of them are the
-- healing they would have needed, and only those within the two casts a heal weighs the death in spare a death as a
-- heal now does, as for a mob held off (guard). Weighed whole as a heal now, a poison that ended its mob sooner was worth 21M beside
-- a warrior at 9% among four mobs and the mage poisoned while 마비 stood at 1M (online 20261122-175211, 17:55:50).
function M.relief(snap, query, mob, seconds, ending)
    if mob.oid == nil or seconds <= 0 then
        return 0
    end
    local key    = tostring(mob.oid)
    local worth  = value.baseline(snap, query)
    local window = 2 * combat.cast(snap) / 1000
    local soon   = math.max(0, math.min(seconds, window - (ending - seconds)))
    local total  = 0
    for _, member in ipairs(party.members(snap)) do
        local drain = type(member.peril) == "table" and (member.peril.drains or {})[key] or nil
        local ally  = drain ~= nil and member.self.ghost == false and query.ally(member.self.name) or nil
        if ally ~= nil then
            local spared = drain * soon
            total        = total + rest.mend(snap, query, member, standing(snap, member, ally), spared,
                spared * 1000 / combat.cast(snap), others_on(snap, query, member), volley(snap, member), worth) + drain * seconds * mending(snap, query, mob, worth, member)
        end
    end
    return total
end

-- The seconds a blow takes off a mob's life, at the pace the crew on it ends it.
function M.shortened(snap, query, mob, damage)
    local rate = score.capability(snap, query).dps.single
    for _, member in ipairs(party.members(snap)) do
        local shared = member.battle
        if member.self.ghost == false and type(shared) == "table" and shared.oid == mob.oid and shared.map == snap.world.map then
            rate = rate + score.capability(member, query).dps.single
        end
    end
    return math.min(damage or 0, (mob.hp or 0) * (mob.ratio or 1)) / math.max(rate, 1e-9)
end

-- The share of the hp a heal of mine gives a crewmate, or me, that is mine to give: what is mine of the blows
-- (escort.owed), or else my heal's part of the heals the better healers beside me have to spare past the blows on it,
-- all of it when they have none to spare. Mine only past the blows, two of three poets got nothing for a heal on a 검황
-- at 23% of its bar under two 흉노 and cast 지진 instead (offline profile wppp, run 20261120-052842); counted whole
-- for the hp a better healer would fill a moment later, a rogue at a third of its bar healed itself over striking back
-- (offline profile trio, run 20261120-064200; user 11-20: a healer whose best is a heal heals the striker, a better
-- healer beside it or not, and a striker strikes).
-- The pace a heal of mine keeps up is its hp a cast, or a delay where it holds one of its own (백호의희원): taken a cast
-- each, a 백호의희원 on a 검성 at half its bar was its whole recovery and spared 66,000,000 of its death, ten times what
-- the cast forwent, and the 진선 cast it at 44% of its bar right after its first one (online 20261202-053138, 135.8s).
local function pace(snap, heal)
    return heal.hp * 1000 / math.max(combat.cast(snap), (heal.delay or 0) * 1000)
end

local function owned(snap, member, heal, share, better)
    if better <= 0 then
        return share
    end
    local spare = better - combat.pressure(snap, member, 1000)
    if spare <= 0 then
        return 1
    end
    local rate = pace(snap, heal)
    return math.max(share, rate / (rate + spare))
end

-- The striker's hp is damage (value.convertible), so the most a crewmate of mine turns an hp of a heal into is what my
-- crew's best striker makes of it in its fight, nothing where no crewmate strikes with its hp; the most of a heal it
-- takes at once is its whole bar, as its strikes spend its hp down to nothing. A striker fallen is raised well within
-- the heal's delay, so it counts as well: left out, two 진선 cast 백호의희원 on themselves nine times while their 검성
-- lay dead (online 20261202-114122). Taken down only to the hp it posts to
-- keep it alive (rest.safe), a 검성 at half its bar was as low as a heal could find it, and 백호의희원 filled it over its
-- bar again and again (offline profile w4pp seeds 6-15, run probe-hb1).
local function stoked(snap, query, seen)
    local best, room, striker = 0, 0, nil
    for _, member in ipairs(party.members(snap)) do
        if member.world.map == snap.world.map then
            local fuel = fuel_of(snap, member, value.fought(snap, member, seen) or quarry(snap, query, member))
            if fuel > best then
                best, room, striker = fuel, member.self.max_hp or 0, member
            end
        end
    end
    return best, room, striker
end

-- A heal that holds a delay of its own (백호의희원) is cast once a delay, so what a cast of it does short of my full bar
-- filled into my crew's striker as damage is lost: the hp it spills past the deficit, and the hp the mana I lack now
-- would have filled. Weighed by the share of the delay my crew needed my heals at that moment, it cost nothing right
-- after a 검성 spent half its bar on a strike, and two 진선 filled that half over its bar within a second, ten times in
-- ten runs (offline profile w4pp seeds 6-15, run probe-hb0). Weighed against the best cast its delay holds back, it
-- waited for the striker's lowest, the 검성 fought at 58% of its bar on average against 65% and the crew gained 10%
-- less a minute (runs probe-hb14 against probe-hb10; user 12-02: cast at full efficiency each time it is ready, as the
-- faster kills keep the crises off).
local function withheld(snap, query, heal, deficit, seen)
    if (heal.delay or 0) <= 0 then
        return 0
    end
    local fuel, room = stoked(snap, query, seen)
    local spell      = magic.spells[heal.name]
    local whole      = heal.hp
    if spell ~= nil and type(spell.hp) == "function" then
        whole = math.max(whole, spell.hp({ mp = recovery.ceiling(snap), hp = snap.self.hp, max_hp = snap.self.max_hp, crew = 1 }))
    end
    local restored = math.min(deficit, heal.hp)
    return (heal.hp - restored + math.max(0, math.min(whole, deficit, room) - restored)) * fuel
end

-- Beside a striker a heal that holds a delay of its own is worth only the damage it turns into: on a crewmate that does
-- not strike with its hp there is none, and its death is kept off by its own guard, heal and distance, so a cast on
-- it is a loss however low it stands. Weighed by the hp it saved and the death it spared, a 진선 at 8% took
-- 백호의희원'첨 from the other 27 times in ten runs, its delay lost to the 검성 (offline profile w4pp seeds 6-15, run
-- probe-hb16; user 12-02: never on a 도사, not even at the edge of death, where a striker strikes with its hp).
local function mended(snap, query, member, current, heal, pooled, worth, seen, mana, share, better)
    local deficit  = math.max(0, (member.self.max_hp or 0) - current)
    local restored = math.min(deficit, heal.hp)
    local target   = value.fought(snap, member, seen)
    local fuel     = fuel_of(snap, member, target or quarry(snap, query, member))
    local lost     = withheld(snap, query, heal, deficit, seen)
    if (heal.delay or 0) > 0 and stoked(snap, query, seen) > 0 then
        local averted = fuel > 0 and rest.mend(snap, query, member, current, restored, pace(snap, heal), others_on(snap, query, member),
            volley(snap, member), worth) or 0
        return owned(snap, member, heal, share, better) * restored * fuel, averted, target, lost
    end
    local saved   = owned(snap, member, heal, share, better) * math.max(restored * fuel,
        recovery.useful(heal.hp, deficit, member.self.max_hp or 0) * value.vigor(member, query, worth, mana))
    local averted = rest.mend(snap, query, member, current, restored, pace(snap, heal),
        others_on(snap, query, member), volley(snap, member), worth)
    return saved, averted, target, lost
end

-- A heal that holds a delay of its own on a striker is weighed against the same heal after the striker's next strike,
-- which spends its hp (the strike's own cost) and leaves less of the heal to spill: worth waiting for where that
-- cast, less the delay it holds idle meanwhile at the heal's pace and the share of the striker's death two volleys
-- bring at the hp it stands at then, comes out ahead. Refused outright within two volleys of that death, it waited
-- for no strike beside the mobs at all, and went into a 검성 at half its bar (run probe-hb18). Each strike halves what is left to gain while the wait costs as much
-- again, so the wait ends of itself. Cast as soon as it paid, 백호의희원 went into a 검성 at half its bar and spilled
-- 38% of what it healed (offline profile w4pp seeds 6-15, run probe-hb16; user 12-02: 25% is better than 50%, 12.5%
-- better still, and the delay is not wasted for it).
local function deferred(snap, query, member, current, heal, worth, seen, mana, share, better)
    local fuel = fuel_of(snap, member, value.fought(snap, member, seen) or quarry(snap, query, member))
    if (heal.delay or 0) <= 0 or fuel <= 0 then
        return nil
    end
    local spend, rate = 0, 0
    for _, choice in ipairs(combat.options(member, {}).strike) do
        if (choice.hp or 0) > 0 and (choice.damage or 0) / choice.hp > rate then
            spend, rate = choice.hp / math.max(member.self.hp or 1, 1), choice.damage / choice.hp
        end
    end
    local gap   = combat.cast(member)
    local later = current * (1 - spend) - combat.pressure(snap, member, gap)
    if spend <= 0 or later <= 0 then
        return nil
    end
    local blows                   = volley(snap, member)
    local risk                    = blows > 0 and math.max(0, math.min(1, (2 * blows - later) / blows)) or 0
    local saved, averted, _, lost = mended(snap, query, member, later, heal, false, worth, seen, mana, share, better)
    local crew, room              = stoked(snap, query, seen)
    return saved + averted - lost - gap / 1000 * math.min(heal.hp, room) * crew / heal.delay - risk * party.death(snap, query, member, worth)
end

-- What a heal of mine cast after the wait given does for a crewmate, the hp it saves and the death it spares, as the
-- heals I weigh count them (heals), with the blows it takes meanwhile: the bar a heal is cast with is weighed the same
-- way (thirst), and nothing for a crewmate I cannot see.
function M.mends(snap, query, member, wait, heal, pooled)
    local ally = query.ally(member.self.name)
    if ally == nil or member.self.ghost ~= false then
        return 0
    end
    local current                 = math.max(0, standing(snap, member, ally) - combat.pressure(snap, member, wait))
    local share, better           = escort.owed(snap, query, snap, party.members(snap))
    local saved, averted, _, lost = mended(snap, query, member, current, heal, pooled, value.baseline(snap, query),
        value.targets(snap), value.spend(snap, query, nil), share, better)
    return saved + averted - lost
end

-- A walk to heal a crewmate out of my sight ends within these steps of where it last posted itself (walker), so one
-- already that near is no walk at all: offered at any distance, a 진선 five steps from the spot its 검황 had posted
-- before walking on across 만리장성1 walked there and arrived at once 12,726 times in 108 seconds, and its crew waited
-- two minutes at the entrance (online 20261128-101809, 10:19:45-10:21:33).
local function arrival()
    return math.min(data.sight.x, data.sight.y)
end

-- A heal that waits on a delay of its own after it is cast (백호의희원, 백호의희원'첨) is cast by one crewmate at a
-- time, the earlier name first, as one 파력무참 is kept up (emitting): cast by two at once on the same 검성, the
-- second of a heal that fills the bar went to waste, and both waited out their delay together (online 20261201-160315,
-- 16:04:57, two 진선 at once on a 검성 at 5% of its bar). Any such heal of the earlier name at least as large holds
-- mine of another name as well, and one smaller does not: held for the same name alone, one 진선's 백호의희원 and the
-- other's 백호의희원'첨 went into one 검성 within 0.2-1s, 21 times in ten runs (offline profile w4pp seeds 6-15, run
-- probe-hb5).
local function taken_turn(snap, heal)
    if (heal.delay or 0) <= 0 then
        return false
    end
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.self.name < snap.self.name then
            local age = math.max(0, (snap.now or 0) - (member.now or snap.now or 0))
            for _, learned in ipairs(member.spells or {}) do
                local data = magic.spells[learned.name]
                if data ~= nil and data.role == "HEAL" and data.delay ~= nil and data.delay ~= 0 and ((member.buff_left or {})[learned.name] or 0) - age <= 0 then
                    local theirs = type(data.hp) == "function" and data.hp({ mp = member.self.mp or 0, crew = 1 }) or (data.hp or 0)
                    if theirs >= heal.hp then
                        return true
                    end
                end
            end
        end
    end
    return false
end

-- Under a 금강불체 no blow lands until it runs out, and then I cast it again each cast until it takes: what I die of is
-- every try failing before the blows of the mobs beside me use up my hp, so the hp a heal on myself adds is worth the
-- share of my death it takes off those odds. The odds fall away as the hp grows, so the heals worth their mana stop
-- where the next guard is safe enough by itself, and they are mine now as far as they fill the casts left before it
-- runs out. A heal of mine larger than my best that holds no delay takes off no more of those odds than that heal
-- cast again would before the guard runs out, past what the casts left cannot fill: counted whole, a 진선 at 38% under
-- four 흉노 with 5s of its guard left weighed 백호의희원 on itself at ten times its 봉황의기원 and cast it (brain unit
-- probe, profile poet4). Weighed as the death two volleys bring at once, a 진선 at 21% under four 흉노 saw a heal of 30,000 change
-- nothing, healed its 검성 through its guard and died as it ran out (online 20261202-035951, 363.6-371.1s; user 12-02:
-- heal what the next guard needs, the danger rising as the guard runs out).
local function guarded(snap, query, worth)
    local guard = combat.invincible(snap)
    if guard <= 0 then
        return nil
    end
    local learned, data = nil, nil
    for _, spell in ipairs(snap.spells or {}) do
        local found = magic.spells[spell.name]
        if found ~= nil and found.role == "BUFF" and found.trigger == "EMERGENCY" and found.self ~= false then
            learned, data = spell, found
        end
    end
    if learned == nil or (snap.self.mp or 0) < (data.mp or 0) then
        return nil
    end
    local blow = battle.burst(recovery.unguarded(snap))
    if blow <= 0 then
        return function()
            return 0
        end
    end
    local keep = math.max(0, 1 - combat.rolled(snap, learned.name, data.chance or 1))
    local function risk(hp)
        return keep ^ (hp / blow)
    end
    local each, price = 0, 0
    for _, heal in ipairs(combat.options(snap, {}).heal) do
        if (heal.delay or 0) <= 0 and heal.hp > each and heal.mp <= (snap.self.mp or 0) then
            each, price = heal.hp, heal.mp
        end
    end
    local death  = party.death(snap, query, snap, worth)
    local mana   = value.spend(snap, query, nil)
    local casts  = math.max(1, math.floor(guard / combat.cast(snap)))
    local hp     = snap.self.hp or 0
    local needed = 0
    while each > 0 and needed < casts and hp + each <= (snap.self.max_hp or 0) and death * (risk(hp) - risk(hp + each)) > price * mana do
        hp     = hp + each
        needed = needed + 1
    end
    local short = 0
    if needed >= casts then
        local top = hp
        while each > 0 and top + each <= (snap.self.max_hp or 0) and death * (risk(top) - risk(top + each)) > price * mana do
            top = top + each
        end
        short = top - hp
    end
    local weight = needed / casts
    return function(restored)
        local counted = math.min(restored, each + short)
        return death * (risk(snap.self.hp) - risk(snap.self.hp + counted)) * weight
    end
end

-- A heal that holds a delay of its own is cast from a full bar by charging (공력증강) right before it: the charge is worth
-- the heal my full bar casts the cast after, on the crewmate it does most for as it will stand then, past the hp the
-- charge takes and the death it exposes me to (recovery.exposure), over the heal my bar casts now. Charged for the
-- bar a 검성 would stand at after its next strike, a 진선 charged 150 times for 27 heals cast after, the rest of the
-- bar spent on 봉황의기원, and stood under a tenth of its hp 46% of the time (run probe-hb12). Charged as the strikers'
-- shortfall grew, a 진선 charged 29.7 times a minute against 1.95 casts of the
-- heal, at half its own bar, and its crew waited on it (offline profile w4pp seeds 6-15, run probe-hb4); charged only
-- by the bar a heal is worth now, it cast the heal from half its bar once its 검성 fell (run probe-hb3; user 12-02:
-- the charge right before 백호의희원, 봉황의기원 never held back for it).
local function primed(snap, query, heal, worth, seen, mana, share, better)
    local spell    = magic.spells[heal.name]
    local charger  = recovery.spells(snap).charge
    local charging = combat.buffs(snap).charge
    if (heal.delay or 0) <= 0 or spell == nil or type(spell.hp) ~= "function" or charger == nil or charging == nil or (charging.chance or 0) <= 0 or
        (snap.self.mp or 0) < charger.mp or taken_turn(snap, heal) then
        return nil
    end
    local full = copy(heal, { hp = spell.hp({ mp = recovery.ceiling(snap), crew = 1 }) })
    if full.hp <= heal.hp then
        return nil
    end
    local land = combat.cast(snap) / charging.chance
    local best = 0
    local now  = 0
    for _, member in ipairs(party.members(snap)) do
        local ally = query.ally(member.self.name)
        if ally ~= nil and member.self.ghost == false then
            local current = standing(snap, member, ally)
            local later   = current - combat.pressure(snap, member, land)
            if later > 0 then
                local saved, averted, _, lost = mended(snap, query, member, later, full, false, worth, seen, mana, share, better)
                local wait                    = deferred(snap, query, member, later, full, worth, seen, mana, share, better)
                if wait == nil or wait <= saved + averted - lost then
                    best = math.max(best, saved + averted - lost)
                end
            end
            local saved, averted, _, lost = mended(snap, query, member, current, heal, false, worth, seen, mana, share, better)
            now = math.max(now, saved + averted - lost)
        end
    end
    if best <= now then
        return nil
    end
    local toll = math.max(0, snap.self.hp - recovery.charged(snap)) * value.vigor(snap, query, worth, mana) +
        recovery.exposure(snap, query) * party.death(snap, query, snap, worth)
    return { self = true, slot = charger.slot, key = charger.name, cost = charger.mp, value = charging.chance * best - toll }
end

-- The hp I restore counts only as far as it is mine to restore (escort.owed); the death a heal may spare meanwhile
-- counts as it does for each of us (rest.mend).
local function heals(snap, query, slots, worth)
    local found         = {}
    local share, better = escort.owed(snap, query, snap, party.members(snap))
    local mana          = value.spend(snap, query, nil)
    local reserve       = recovery.draining(snap) and 0 or recovery.spare(snap) + escort.margin(snap, query)
    local seen          = value.targets(snap)
    local options       = combat.options(snap, {})
    local casts         = { table.unpack(options.heal) }
    local spread        = {}
    for _, heal in ipairs(options.group) do
        table.insert(casts, heal)
        spread[heal.name] = true
    end
    for _, member in ipairs(party.members(snap)) do
        local ally = query.ally(member.self.name)
        if ally == nil and member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil and (member.self.hp or 0) < (member.self.max_hp or 0) then
            local best = 0
            for _, heal in ipairs(combat.options(snap, {}).heal) do
                if heal.others and slots[heal.name] ~= nil then
                    best = math.max(best, math.min(heal.hp, member.self.max_hp - member.self.hp))
                end
            end
            local steps = math.abs(member.world.x - snap.world.x) + math.abs(member.world.y - snap.world.y)
            if best > 0 and steps > arrival() then
                local fuel    = fuel_of(snap, member, value.fought(snap, member, seen) or quarry(snap, query, member))
                local averted = rest.mend(snap, query, member, member.self.hp, best, best * 1000 / combat.cast(snap),
                    others_on(snap, query, member), volley(snap, member), worth)
                table.insert(found, {
                    urgent = combat.pressure(snap, member, combat.cast(snap)) >= member.self.hp,
                    walk = { x = member.world.x, y = member.world.y },
                    averted = averted,
                    value = best * fuel + averted - steps * (snap.pace.step or data.walk) / 1000 * worth.value,
                })
            end
        end
        local current = standing(snap, member, ally)
        local deficit = (member.self.max_hp or 0) - current
        local memory  = snap.record.memory.battle
        local dying   = 2 * volley(snap, member) >= current
        if ally ~= nil and deficit > 0 and member.self.ghost == false then
            for _, heal in ipairs(casts) do
                local refused = memory ~= nil and memory.oid == ally.oid and memory.refused == heal.name
                if heal.others and slots[heal.name] ~= nil and heal.mp + (dying and 0 or reserve) <= (snap.self.mp or 0) and refused == false and combat.ready(snap, heal.name) and
                    taken_turn(snap, heal) == false then
                    local saved, averted, target, lost = mended(snap, query, member, current, heal, spread[heal.name],
                        worth, seen, mana, share, better)
                    local later = deferred(snap, query, member, current, heal, worth, seen, mana, share, better)
                    if later ~= nil and later > saved + averted - lost then
                        lost = lost + later
                    end
                    table.insert(found, {
                        urgent = dying,
                        dies = current / math.max(combat.pressure(snap, member, 1000), 1e-9),
                        oid = ally.oid,
                        slot = slots[heal.name],
                        key = heal.name,
                        cost = heal.mp,
                        averted = averted,
                        saved = saved - lost,
                        value = saved + averted - lost - heal.mp * value.spend(snap, query, target),
                    })
                end
            end
        end
    end
    for _, heal in ipairs(casts) do
        if heal.others and slots[heal.name] ~= nil and combat.ready(snap, heal.name) then
            local charge = primed(snap, query, heal, worth, seen, mana, share, better)
            if charge ~= nil then
                table.insert(found, charge)
            end
        end
    end
    -- A group heal mends every crewmate it reaches in one cast, so a cast of it is worth what it saves on all of them
    -- (백호의희원'첨, spell.heal_group_baekho): weighed on the one crewmate it was offered for, what it gave the others
    -- went uncounted (user 11-17: 백호의희원'첨 finished on the server and in the bot). Each counts less what it loses
    -- there: pooled without the losses, 백호의희원'첨 offered for a 진선 carried what it filled into the 검성 without its
    -- spill and was cast 44 times in ten runs (offline profile w4pp seeds 6-15, run probe-hb17).
    local pooled = {}
    for _, entry in ipairs(found) do
        if spread[entry.key] then
            pooled[entry.key] = (pooled[entry.key] or 0) + entry.saved
        end
    end
    for _, entry in ipairs(found) do
        if spread[entry.key] then
            entry.value = entry.value + (pooled[entry.key] - entry.saved)
        end
    end
    local deficit    = snap.self.max_hp - snap.self.hp
    local mine       = snap.self.hp / math.max(combat.pressure(snap, snap, 1000), 1e-9)
    local worthwhile = {}
    for _, heal in ipairs(combat.options(snap, {}).heal) do
        if slots[heal.name] ~= nil and heal.mp <= (snap.self.mp or 0) and heal.hp <= deficit and heal.hp > combat.pressure(snap, snap, combat.cast(snap)) and combat.ready(snap, heal.name) then
            table.insert(worthwhile, heal)
        end
    end
    if #worthwhile > 0 and combat.pressure(snap, snap, 2 * combat.cast(snap)) >= snap.self.hp then
        local kept = {}
        for _, entry in ipairs(found) do
            if entry.dies == nil or entry.dies < mine then
                table.insert(kept, entry)
            end
        end
        if #kept < #found then
            local top = 0
            for _, entry in ipairs(found) do
                top = math.max(top, entry.value)
            end
            found = kept
            for _, heal in ipairs(worthwhile) do
                table.insert(found, {
                    self = true,
                    urgent = true,
                    slot = slots[heal.name],
                    key = heal.name,
                    cost = heal.mp,
                    value = top + heal.hp,
                })
            end
            return found
        end
    end
    -- A heal on myself forgoes what its delay holds back as one on a crewmate does (mended): counted whole up to the
    -- deficit, two 진선 at 58% and 62% of their bars cast 백호의희원 on themselves while their 검성 fought on (online
    -- 20261202-024135, 152.7s).
    if #found > 0 and deficit > 0 then
        local shared  = (snap.record.memory.battle or {}).oid
        local engaged = shared ~= nil and seen[shared] or nil
        local fuel    = engaged ~= nil and value.convertible(snap, engaged) or 0
        local covered = guarded(snap, query, worth)
        for _, heal in ipairs(combat.options(snap, {}).heal) do
            if slots[heal.name] ~= nil and heal.mp + reserve <= (snap.self.mp or 0) and combat.ready(snap, heal.name) and
                ((heal.delay or 0) <= 0 or stoked(snap, query, seen) <= 0) then
                local restored = math.min(deficit, heal.hp)
                local saved    = owned(snap, snap, heal, share, better) * math.max(restored * fuel,
                        recovery.useful(heal.hp, deficit, snap.self.max_hp or 0) * value.vigor(snap, query, worth, mana)) -
                    withheld(snap, query, heal, deficit, seen)
                table.insert(found, {
                    self = true,
                    slot = slots[heal.name],
                    key = heal.name,
                    cost = heal.mp,
                    value = saved + (covered ~= nil and covered(restored) or rest.mend(snap, query, snap, snap.self.hp, restored, pace(snap, heal),
                        escort.healing(snap, query) + recovery.natural(snap), battle.burst(snap), worth)) - heal.mp * value.spend(snap, query, engaged),
                })
            end
        end
    end
    return found
end

-- The hp a blow takes off a crewmate, or off me, costs the cheaper of my heal that mends it and what the one struck
-- gets it back for (value.vigor) from the heals its crew spares it, the shop and its own recovery. Priced by my own
-- heal alone, a 검황 whose small heal spends the mana of its strikes put an hp at 1,070,000, twice what a second of
-- its time is worth, valued a 유인 at 40,345,028,988 over a strike forgoing 5,107,374, and drew mobs off its rogue
-- 69 times in its first 287s, 유인 after 유인 at 18% of its hp (offline wrpp 184458).
-- Holding a mob off a crewmate, or off me, is worth the death it spares within two casts and the healing its blows
-- would have needed while it is held. Weighed only by the time it takes off the fight, 마비 was worth nothing: a mage
-- beside four skeletons never held one off its warrior, which fell under a quarter of its hp 152 times in 11 minutes
-- (online WA+MA 152615).
-- What a crewmate's fight with a mob beside it comes to, and its peril, are the same for every mob and spell weighed
-- in a look, so each is worked out once: worked out anew for each, a 검성's look with 유인 among its answers took
-- 183ms at the median against 38ms for the rest (online 20261201-133714).
local outcomes = setmetatable({}, { __mode = "k" })

local function outcome(snap, query, member, mob)
    local seen = outcomes[snap]
    if seen == nil then
        seen           = setmetatable({}, { __mode = "k" })
        outcomes[snap] = seen
    end
    local mine = seen[member]
    if mine == nil then
        mine         = {}
        seen[member] = mine
    end
    if mine[mob.oid] == nil then
        mine[mob.oid] = combat.outcome(member, query, mob, nil, nil)
    end
    return mine[mob.oid]
end

local leaves = setmetatable({}, { __mode = "k" })

local function left(snap, query, member, current, worth)
    local seen = leaves[snap]
    if seen == nil then
        seen         = setmetatable({}, { __mode = "k" })
        leaves[snap] = seen
    end
    if seen[member] == nil then
        seen[member] = leaving(snap, query, member, current, worth) or false
    end
    return seen[member] or nil
end

local function guard(snap, query, member, mob, current, chance, held, before, worth)
    if held <= 0 or mob.x == nil or combat.hits(mob) == false or (mob.speed or 0) <= 0 or math.abs(mob.x - member.world.x) + math.abs(mob.y - member.world.y) ~= 1 then
        return 0
    end
    local window  = 2 * combat.cast(snap)
    local blows   = combat.pressure(snap, member, window)
    local _, high = combat.spread(member, mob)
    local rest    = blows - high * window / mob.speed
    local spared  = blows > 0 and math.exp(-current / blows) - (rest > 0 and math.exp(-current / rest) or 0) or 0
    local kept    = combat.blow(member, mob) * math.min(held, before.time) / mob.speed
    local leave   = left(snap, query, member, current, worth)
    local stays   = 0
    if leave ~= nil and leave.drains[tostring(mob.oid)] ~= nil then
        local spared_hp = leave.drains[tostring(mob.oid)] * math.min(held / 1000, leave.clear)
        stays           = math.min(spared_hp, leave.short) / leave.short * leave.cost
    end
    return chance * math.max(0, spared) * party.death(snap, query, member, worth) + kept * mending(snap, query, mob, worth, member) + stays
end

-- 유인 holds a mob on me for the server's lock (ai::provoke, TARGET_LOCK_DURATION, its buff_time) whatever threat the
-- crew holds on it, so it is worth what holding that mob off the crewmate it is on spares there (guard), less what the
-- same mob costs me meanwhile, the death its blows add to mine and the healing they need, and the cast; a mob already
-- held is marked as a debuff is, as its target is not posted to me. Never weighed, a 검황 that knew it left the 흉노 on
-- its poets, which healed with them beside them until one had 100 hp (online 20261120-150550, 흉노족2-).
local function taunts(snap, query, slots, worth)
    local found   = {}
    local learned = nil
    for name, slot in pairs(slots) do
        local spell = magic.spells[name]
        if spell ~= nil and spell.role == "TAUNT" then
            learned = { name = name, slot = slot, mp = spell.mp or 0, held = (spell.buff_time or 0) * 1000 }
        end
    end
    if learned == nil or snap.world.x == nil or learned.mp > recovery.free(snap) or combat.can_cast(snap) == false then
        return found
    end
    local held   = learned.held
    local window = 2 * combat.cast(snap)
    local blows  = combat.pressure(snap, snap, window)
    local cost   = combat.cast(snap) / 1000 * worth.value + learned.mp * value.spend(snap, query, nil)
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
            local current = standing(snap, member, query.ally(member.self.name))
            for _, mob in ipairs(snap.world.mobs or {}) do
                if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 and math.abs(mob.x - member.world.x) + math.abs(mob.y - member.world.y) == 1 and applied(snap, mob.oid)[learned.name] == nil and battle.aim(snap, mob, snap) ~= "ME" and battle.aim(snap, mob, member) ~= "OTHER" then
                    local before  = outcome(snap, query, member, mob)
                    local spared  = guard(snap, query, member, mob, current, 1, held, before, worth)
                    local _, high = combat.spread(snap, mob)
                    local more    = blows + high * window / mob.speed
                    local risk    = (more > 0 and math.exp(-snap.self.hp / more) or 0) - (blows > 0 and math.exp(-snap.self.hp / blows) or 0)
                    local taken   = math.max(0, risk) * party.death(snap, query, snap, worth) +
                        combat.blow(snap, mob) * math.min(held, before.time) / mob.speed * mending(snap, query, mob, worth, snap)
                    local gain    = spared - taken - cost
                    if gain > 0 then
                        table.insert(found, {
                            oid    = mob.oid,
                            slot   = learned.slot,
                            key    = learned.name,
                            debuff = learned.name,
                            cost   = learned.mp,
                            value  = gain,
                        })
                    end
                end
            end
        end
    end
    return found
end

-- A debuff of a group only one of which a mob bears (저주, 혼마술) is worth what it adds over the strongest one a
-- crewmate here can cast: cast first, the weaker one barred the stronger, and a mage cursed ten mobs its poet was
-- casting 혼마술 at (online WA+PO+MA 150824).
local function exclusive(snap, query, name)
    local crew  = escort.present(snap, query)
    local found = {}
    for _, group in ipairs(data.debuffs or {}) do
        local inside = false
        for _, member in ipairs(group) do
            inside = inside or member == name
        end
        for _, member in ipairs(inside and group or {}) do
            if member ~= name and crew ~= nil and crew.assist[member] then
                found[member] = true
            end
        end
    end
    return found
end

-- The hp a poison of mine takes off a mob in its ticks, short of the hp the ticks leave it as its bar shows it
-- (combat.floor). The server counts each tick as my blow (caster:damage_to), so the mob turns on me for them as for a
-- hit (battle.tally).
local function ticked(snap, mob, name)
    local spell     = magic.spells[name]
    local remaining = (mob.hp or 0) * (mob.ratio or 1)
    if spell == nil or (spell.dot or 0) <= 0 or remaining <= 0 then
        return 0
    end
    local weak  = combat.debuffs(snap, copy(mob, { applied = { [name] = true } }))
    local dealt = weak.dot * (mob.hp or 0) * weak.dot_time / ((magic.buff_tick or 1) * 1000)
    return math.max(0, math.min(dealt, remaining - combat.floor(mob, spell)))
end

local function debuffs(snap, query, slots, worth)
    local found   = {}
    local seen    = value.targets(snap)
    local helper  = escort.crew({ snap }, query)
    local guarded = { snap }
    local engaged = {}
    for _, member in ipairs(party.members(snap)) do
        table.insert(guarded, member)
    end
    for _, member in ipairs(guarded) do
        local own     = member == snap
        local shared  = own == false and member.battle or nil
        local list    = {}
        local chosen  = type(shared) == "table" and shared.map == snap.world.map and seen[shared.oid] or nil
        local ally    = own == false and query.ally(member.self.name) or nil
        local current = own and snap.self.hp or standing(snap, member, ally)
        local awaited = {}
        if chosen ~= nil then
            table.insert(list, chosen)
            for _, oid in ipairs(shared.awaiting ~= nil and shared.awaiting.mobs or {}) do
                local held = seen[oid]
                awaited[oid] = true
                if held ~= nil and held ~= chosen then
                    table.insert(list, held)
                end
            end
        end
        if member.world.map == snap.world.map and member.world.x ~= nil then
            for _, near in ipairs(snap.world.mobs or {}) do
                if near ~= chosen and awaited[near.oid] == nil and near.x ~= nil and combat.hits(near) and math.abs(near.x - member.world.x) + math.abs(near.y - member.world.y) == 1 then
                    table.insert(list, near)
                end
            end
        end
        for _, mob in ipairs(member.self.ghost == false and list or {}) do
            local names   = applied(snap, mob.oid)
            local context = escort.context(member, query, mob, helper, nil, 0)
            local before  = combat.outcome(member, query, copy(mob, { applied = names }), nil, context.aid)
            for name, slot in pairs(slots) do
                local spell = magic.spells[name]
                local cost  = spell ~= nil and spell.mp or nil
                if spell ~= nil and spell.role == "DEBUFF" and names[name] == nil and type(cost or 0) == "number" and (cost or 0) <= recovery.free(snap) and (own == false or spell.paralysis or spell.blind) then
                    local rivals = exclusive(snap, query, name)
                    local base   = next(rivals) ~= nil and copy(names, rivals) or names
                    local from   = base == names and before or combat.outcome(member, query, copy(mob, { applied = base }), nil, context.aid)
                    local after  = combat.outcome(member, query, copy(mob, { applied = copy(base, { [name] = true }) }),
                        nil, context.aid)
                    local saved  = own == false and from.time < math.huge and math.max(0, from.time - after.time) / math.max(from.time, 1) or 0
                    local held   = combat.debuffs(member, copy(mob, { applied = { [name] = true } })).disable
                    local chance = held / math.max((spell.buff_time or 0) * 1000, 1)
                    local kept   = (spell.paralysis or spell.blind) and next(rivals) == nil and guard(snap, query, member, mob, current, chance, held, before, worth) or 0
                    local cut    = own == false and from.time < math.huge and math.max(0, from.time - after.time) / 1000 or 0
                    kept         = math.max(kept, M.relief(snap, query, mob, cut, from.time / 1000))
                    -- A curse on a mob a striker holds its strike for is worth what the strike gains by it, every one
                    -- of them the strike waits for: weighed by the fight alone, the 혼마술 on a 흉노평민 its 검황 held a
                    -- strike for was none of a 진선's choices, and three 진선 cast 신령의기원 while the 검황 swung at it
                    -- five times (offline profile wppp seed 8, 287.4-290.0s, run 20261127-020849).
                    local due    = awaited[mob.oid] ~= nil and spell.stats ~= nil and shared.awaiting.gain or 0
                    if saved > 0 or kept > 0 or due > 0 then
                        local fought = own == false and spell.stats ~= nil and value.fought(snap, member, seen) or nil
                        local sooner = due +
                            (from.time < math.huge and after.time > 0 and combat.cast(snap) * (1 / after.time - 1 / from.time) * combat.gain(mob, member) * (mob.ratio or 1) or 0)
                        table.insert(found, {
                            oid = mob.oid,
                            slot = slot,
                            key = name,
                            debuff = name,
                            cost = cost or 0,
                            ticks = ticked(snap, mob, name),
                            fighter = fought ~= nil and fought.oid == mob.oid and member or nil,
                            sooner = sooner,
                            value = saved * combat.gain(mob, member) * (mob.ratio or 1) + kept + due - (cost or 0) * value.spend(snap, query, mob),
                        })
                    end
                end
            end
            engaged[mob.oid] = true
        end
    end
    -- A mob in sight that nobody fights yet takes the ticks of a poison until it is reached, so poisoned first it is
    -- that much of its kill done meanwhile, short of the hp the poison never takes (dot_floor). Poisoned only once it
    -- was fought, five skeletons in sight were fought one after another at full hp (user 11-14, online WA+MA 152615).
    -- A mob that would not come by itself is drawn by the ticks, and its blows on me while poisoned are the cost. Only
    -- prey the crew hunts here and may fight where it stands is poisoned (field.fightable): poisoned beyond that, a mob
    -- at 1% six tiles off that nobody was allowed to strike was poisoned again each time the ticks ran out, and the
    -- crew waited on it for five minutes (online 004028, 00:43:36-00:48:30).
    -- A debuff that weakens the mob (stats: 혼마술, 저주) is laid on such a mob as well when another is to fight it,
    -- worth the kill time it saves the vanguard, for the part of that fight it still lasts once the vanguard gets
    -- there, and cast now only as much as the casts I have left before the vanguard gets there do not cover it: a curse
    -- that can wait n more casts is worth a share of 1/(n+1) now, so the mob nearest the vanguard is cursed first and a
    -- heal goes before one far off (user 11-23: the mobs nearest the crew, the striker above all, first). Weighed only once a crewmate stood beside the mob, 51 of a poet's 58 혼마술 came after its warrior's first
    -- blow, a median 2.8s after, and 149 of 200 kills had none (online 20261122-165350; user 11-22: with room to spare
    -- a poet curses first, in a fight or not).
    local fought  = snap.record.memory.battle
    local plan    = party.plan(snap, query)
    local hunted  = {}
    local ahead   = {}
    local lead    = #(snap.group or {}) > 0 and party.vanguard_name(snap, query) or nil
    local striker = nil
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        for _, name in ipairs(floor.map == snap.world.map and floor.targets or {}) do
            hunted[name] = true
        end
    end
    for _, member in ipairs(party.members(snap)) do
        if member.self.name == lead and member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
            striker = member
        end
    end
    local field = require("brain.tasks.field")
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.oid ~= nil and engaged[mob.oid] == nil and mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 and (fought == nil or fought.oid ~= mob.oid) and math.abs(mob.x - snap.world.x) <= data.sight.x and math.abs(mob.y - snap.world.y) <= data.sight.y and hunted[mob.name] ~= nil and field.fightable(snap, query, mob) then
            local names     = copy(applied(snap, mob.oid), mob.applied or {})
            local remaining = (mob.hp or 0) * (mob.ratio or 1)
            for name, slot in pairs(slots) do
                local spell = magic.spells[name]
                local cost  = spell ~= nil and spell.mp or nil
                if spell ~= nil and spell.role == "DEBUFF" and (spell.dot or 0) > 0 and names[name] == nil and type(cost or 0) == "number" and (cost or 0) <= recovery.free(snap) and remaining > 0 then
                    local weak     = combat.debuffs(snap, copy(mob, { applied = { [name] = true } }))
                    local dealt    = ticked(snap, mob, name)
                    local done     = dealt / remaining
                    local drawn    = mob.attack ~= "AGGRESSIVE" and combat.blow(snap, mob) * weak.dot_time / mob.speed * mending(snap, query, mob, worth, snap) or 0
                    local worth_of = done * combat.gain(mob, snap) - drawn - (cost or 0) * value.spend(snap, query, mob)
                    if done > 0 then
                        table.insert(found, {
                            oid = mob.oid,
                            slot = slot,
                            key = name,
                            debuff = name,
                            cost = cost or 0,
                            ticks = dealt,
                            value = worth_of,
                        })
                    end
                elseif spell ~= nil and spell.role == "DEBUFF" and spell.stats ~= nil and striker ~= nil and names[name] == nil and type(cost or 0) == "number" and (cost or 0) <= recovery.free(snap) and remaining > 0 then
                    local base    = copy(names, exclusive(snap, query, name))
                    local context = escort.context(striker, query, mob, helper, nil, 0)
                    local from    = combat.outcome(striker, query, copy(mob, { applied = base }), nil, context.aid)
                    local after   = combat.outcome(striker, query, copy(mob, { applied = copy(base, { [name] = true }) }),
                        nil, context.aid)
                    local reach   = (math.abs(mob.x - striker.world.x) + math.abs(mob.y - striker.world.y)) * ((striker.pace or {}).step or data.walk)
                    local covered = math.max(0,
                        math.min(1, ((spell.buff_time or 0) * 1000 - reach) / math.max(after.time, 1)))
                    local saved   = from.time < math.huge and math.max(0, from.time - after.time) / math.max(from.time, 1) * covered or 0
                    local cast    = combat.cast(snap)
                    if saved > 0 then
                        table.insert(ahead, {
                            oid = mob.oid,
                            slot = slot,
                            key = name,
                            debuff = name,
                            cost = cost or 0,
                            ticks = 0,
                            value = saved * combat.gain(mob, striker) * (mob.ratio or 1) * cast / (cast + reach) - (cost or 0) * value.spend(snap, query, mob),
                        })
                    end
                end
            end
        end
    end
    -- A mob the plan of a crewmate's area cast waits to see cursed is worth what its curse adds to that cast
    -- (policies.sweep), so it is cursed ahead of the others.
    local posted = require("brain.policies.sweep").posted(snap)
    local listed = {}
    for _, list in ipairs(posted ~= nil and posted.curse ~= nil and { found, ahead } or {}) do
        for _, entry in ipairs(list) do
            local spell = magic.spells[entry.key]
            local more  = spell ~= nil and spell.stats ~= nil and posted.curse[tostring(entry.oid)] or nil
            if more ~= nil then
                entry.value                 = math.max(entry.value, more * worth.value - (entry.cost or 0) * value.spend(snap, query, nil))
                listed[tostring(entry.oid)] = true
            end
        end
    end
    -- A mob of that plan no fight of ours offers a curse for (one beside the caster that waits and strikes nothing) is
    -- offered all the same: left to the fights, two 진선 had cursed 9 of 20 흉노 when the cast was due (offline staged
    -- scene, profile w4pp seed 6).
    for _, mob in ipairs(posted ~= nil and posted.curse ~= nil and snap.world.mobs or {}) do
        local more = mob.oid ~= nil and mob.x ~= nil and listed[tostring(mob.oid)] == nil and posted.curse[tostring(mob.oid)] or nil
        if more ~= nil then
            local names = copy(applied(snap, mob.oid), mob.applied or {})
            for name, slot in pairs(slots) do
                local spell = magic.spells[name]
                if spell ~= nil and spell.role == "DEBUFF" and spell.stats ~= nil and names[name] == nil and type(spell.mp or 0) == "number" and (spell.mp or 0) <= recovery.free(snap) then
                    table.insert(ahead, {
                        oid = mob.oid,
                        slot = slot,
                        key = name,
                        debuff = name,
                        cost = spell.mp or 0,
                        ticks = 0,
                        value = more * worth.value - (spell.mp or 0) * value.spend(snap, query, mob),
                    })
                end
            end
        end
    end
    return found, ahead
end

local function pending(snap, member, name, spell)
    local at = (snap.record.memory.warded or {})[member.self.name .. "|" .. name]
    return at ~= nil and snap.now - at < (spell.buff_time or 0) * 1000 and (member.now or 0) <= at
end

function M.ward(snap, query, target, name, worth, current)
    local spell  = magic.spells[name]
    local mana   = value.mana(snap, query)
    local plan   = party.plan(snap, query)
    local pain   = plan ~= nil and plan.pain or 0
    local derate = ((spell.boost or {}).damage_derate or 0) / 1000
    local share  = derate / (1 + derate)
    local armor  = (spell.boost or {}).buff_phydef or 0
    if armor > 0 then
        local defense = target.self.phydef or 0
        share = 1 - combat.mitigate(100, defense - armor, 0) / math.max(combat.mitigate(100, defense, 0), 1)
    end
    local saved = math.max(pain, 1) * (spell.buff_time or 0) * share
    local cost  = (spell.mp or 0) * mana
    local blows = combat.pressure(snap, target, 2 * combat.cast(snap))
    local hp    = math.max(current or target.self.hp or 0, 1)
    local kept  = math.exp(-blows / hp)
    return math.max(saved * value.vigor(target, query, worth, mana), share * party.death(snap, query, target, worth)) * kept - cost
end

-- A ward is cast on whoever it spares, its caster as well (spell.buff_cast takes any life): kept to the crew, a poet
-- cast 보호 on its warrior and took the blows of the skeletons held beside it at full weight, 300-400 each, until its
-- mana ran out and it fled (offline WA+PO 세작 seed 0, 690-724s, run 042648).
local function wards(snap, query, slots, worth)
    local found   = {}
    local targets = { { member = snap, hp = snap.self.hp } }
    for _, member in ipairs(party.members(snap)) do
        local ally = query.ally(member.self.name)
        if ally ~= nil and member.self.ghost == false then
            table.insert(targets, { member = member, oid = ally.oid, hp = standing(snap, member, ally) })
        end
    end
    for _, target in ipairs(targets) do
        local member = target.member
        for name, slot in pairs(slots) do
            local spell = magic.spells[name]
            if combat.warding(name) and combat.warded(member.buffs, name) == false and (spell.mp or 0) <= recovery.free(snap) and pending(snap, member, name, spell) == false then
                table.insert(found, {
                    oid = target.oid,
                    self = target.oid == nil,
                    slot = slot,
                    key = name,
                    ward = member.self.name .. "|" .. name,
                    cost = spell.mp or 0,
                    value = M.ward(snap, query, member, name, worth, target.hp),
                })
            end
        end
    end
    return found
end

local function covers(spell, center, member)
    local reach = spell.radius or 0
    return member.world.map == center.map and member.world.x ~= nil and center.x ~= nil and math.abs(member.world.x - center.x) <= reach and
        math.abs(member.world.y - center.y) <= reach
end

local function fought(snap, query, time, rate)
    local plan   = party.plan(snap, query)
    local hunted = {}
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        if floor.map == snap.world.map then
            for _, name in ipairs(floor.targets or {}) do
                hunted[name] = true
            end
        end
    end
    local pool = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and hunted[mob.name] then
            return time
        elseif mob.x ~= nil and (combat.seeks(mob) or battle.attacking(snap, mob)) then
            pool = pool + (mob.hp or 0) * (mob.ratio or 1)
        end
    end
    return math.min(time, pool / math.max(rate, 1e-9))
end

-- An aura that raises the blows of those about me waits 120s for its next cast and is on for 45s, so it is cast as the
-- fight starts and where it lasts. Before a striker of my crew stands beside a mob by the end of my cast, waiting for
-- that beats casting: the seconds it is on ahead of the fight are lost and the wait puts the next cast off by no more.
-- From there the fight is as long as the mobs in sight take one after another at the floor's pace (as 차폐 counts it,
-- plan floor tempo), then the share of its time the crew fights on this floor (its kills with their walks over its
-- kills without), and no longer than the walk of a striker that is leaving the floor takes to its exit. Taken to last
-- the whole 45s wherever a mob the crew hunts was in sight, three 진선 cast 파력무참 3 times of 14 while their 검성
-- walked to the next floor, 6 to 10s before its first kill and once with mobs about it for 24 of the 45s (online
-- 20261129-185305, 123s, 309s and 737s; user 11-30: cast as the strikers close on the mobs and the fight is to last,
-- not kept up as 무장 and 보호 are).
local function clash(snap, query, time, team)
    local plan       = party.plan(snap, query)
    local hunted     = {}
    local pace, duty = 0, 0
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        if floor.map == snap.world.map then
            for _, name in ipairs(floor.targets or {}) do
                hunted[name] = true
            end
            pace = floor.tempo or 0
            duty = pace > 0 and math.min(1, (floor.kills or 0) / pace) or 0
        end
    end
    local strikers = {}
    for _, member in ipairs(team) do
        if score.melee(member, query) and member.world.map == snap.world.map and member.world.x ~= nil then
            table.insert(strikers, member)
        end
    end
    local count, soonest = 0, math.huge
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and (hunted[mob.name] or combat.seeks(mob) or battle.attacking(snap, mob)) then
            count = count + 1
            for _, member in ipairs(strikers) do
                soonest = math.min(soonest, math.max(0, math.abs(mob.x - member.world.x) + math.abs(mob.y - member.world.y) - 1) * data.walk)
            end
            if #strikers == 0 then
                soonest = 0
            end
        end
    end
    local usual = time * duty
    if count == 0 or soonest > combat.cast(snap) then
        return 0, usual
    end
    local open = time
    for _, member in ipairs(strikers) do
        local going = member.going
        if type(going) == "table" and going.map == snap.world.map and going.x ~= nil and query.warp ~= nil and query.warp(going.map, going.x, going.y) == true then
            open = math.min(open, (math.abs(going.x - member.world.x) + math.abs(going.y - member.world.y)) * data.walk / 1000)
        end
    end
    local held = pace > 0 and math.min(open, count / pace) or open
    return held + (open - held) * duty, usual
end

local function knows(member, name)
    for _, learned in ipairs(member.spells or {}) do
        if learned.name == name then
            return true
        end
    end
    return false
end

local function emitting(snap, name)
    local spots = {}
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
            local age  = math.max(0, (snap.now or 0) - (member.now or snap.now or 0))
            local lock = ((member.buff_left or {})[name] or 0) - age
            if combat.warded(member.buffs, name) then
                table.insert(spots, { world = member.world, held = true })
            elseif knows(member, name) and lock <= 0 and member.self.name < snap.self.name then
                table.insert(spots, { world = member.world, held = false })
            end
        end
    end
    return spots
end

-- An aura goes where its holder goes and a crew hunts together, so an aura a crewmate holds reaches every member it
-- shares a screen with: judged three tiles round where the holder last posted itself, a poet 19s behind its crew saw
-- its 파력무참 reach nobody and the other poet cast a second one over the same four (offline profile wrpp seed 0, 66s
-- and 85s). One whose turn it is only reaches the members its cast would: weighed by the screen, a poet whose own
-- aura would cover nobody would keep the later one waiting for a cast it never makes.
local function reached(spell, spots, member)
    for _, spot in ipairs(spots) do
        local world = spot.world
        local near  = member.world.map == world.map and member.world.x ~= nil and world.x ~= nil and math.abs(member.world.x - world.x) <= data.sight.x and
            math.abs(member.world.y - world.y) <= data.sight.y
        if (spot.held and near) or (spot.held == false and covers(spell, world, member)) then
            return true
        end
    end
    return false
end

function M.aura(snap, query, name, worth)
    local spell  = magic.spells[name]
    local boost  = (magic.spells[spell.aura] or {}).boost or {}
    local derate = (boost.damage_derate or 0) / 1000
    local time   = spell.buff_time or 0
    local mana   = value.mana(snap, query)
    local window = 2 * combat.cast(snap)
    local front  = party.vanguard_name(snap, query) or snap.self.name
    local plan   = party.plan(snap, query)
    local team   = { snap }
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false then
            table.insert(team, member)
        end
    end
    local held  = emitting(snap, name)
    local total = 0
    local rows  = {}
    for _, member in ipairs(team) do
        local dps = score.capability(member, query).dps.single
        total     = total + dps
        if covers(spell, snap.world, member) and combat.warded(member.buffs, spell.aura) == false and reached(spell, held, member) == false then
            local buffs = { table.unpack(member.buffs or {}) }
            table.insert(buffs, spell.aura)
            local boosted = setmetatable({ buffs = buffs }, { __index = member })
            local guard   = combat.buffs(member).derate
            -- The blows a member takes change only by the derate the aura brings (life::calculate_damage divides by
            -- the target's damage_derate); its damage_rate scales the member's own blows (interaction.lua). Counted on
            -- the blows taken as well, 파력무참 came out at -14M to -4.0e9 in most decisions where it stood ready beside a
            -- 검황 under 흉노, and the poets all but never cast it (offline profile wrpp seed 0, run 20261120-152239).
            table.insert(rows, {
                member = member,
                dps    = dps,
                dealt  = score.capability(boosted, query).dps.single / math.max(dps, 1e-9) / (1 + derate),
                taken  = guard / (guard + derate),
            })
        end
    end
    local boosted = total
    for _, row in ipairs(rows) do
        boosted = boosted + row.dps * (row.dealt - 1)
    end
    local fight = fought(snap, query, time, boosted)
    local span  = fight
    -- Cast now, the next cast comes a delay later, and held for the fight after this one it is on for the share of
    -- its time the crew fights here: the fight it is on for now is worth what it adds over that one, which the wait
    -- puts off by this fight's share of the delay.
    if derate == 0 and (spell.delay or 0) > 0 then
        local usual
        fight, usual = clash(snap, query, time, team)
        span         = fight * (1 + usual / spell.delay) - usual
    end
    local gain = -(spell.mp or 0) * mana - combat.cast(snap) / 1000 * worth.value
    for _, row in ipairs(rows) do
        local blows = combat.pressure(snap, row.member, window)
        local hp    = math.max(row.member.self.hp or 0, 1)
        local risk  = blows > 0 and math.exp(-hp / (blows * row.taken)) - math.exp(-hp / blows) or 0
        local pain  = math.max(blows / window * 1000,
            row.member.self.name == front and plan ~= nil and plan.pain or 0)
        gain        = gain + worth.value * span * row.dps / math.max(total, 1e-9) * (row.dealt - 1) - pain * fight * (row.taken - 1) * value.vigor(row.member, query, worth, mana) -
            risk * party.death(snap, query, row.member, worth)
    end
    return gain
end

-- The strikers an aura of mine that is on raises the blows of, each with the tiles it reaches them from and what it
-- adds to the hunt a second while it does: where I stand is weighed by it (spacing.place). With no such weight three
-- 진선 stood within the three tiles of their 검성 for 61 to 73% of the time their 파력무참 was on and 51 to 62% of the
-- time it was not (online 20261129-185305; user 11-30: under 파력무참 keep as close to the striker as can be).
function M.reaching(snap, query)
    local found = {}
    local worth = nil
    for _, name in ipairs(snap.buffs or {}) do
        local spell = magic.spells[name]
        local boost = spell ~= nil and spell.aura ~= nil and (magic.spells[spell.aura] or {}).boost or nil
        if boost ~= nil and boost.damage_derate == nil then
            worth       = worth or value.baseline(snap, query)
            local total = score.capability(snap, query).dps.single
            local rows  = {}
            for _, member in ipairs(party.members(snap)) do
                if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
                    local dps = score.capability(member, query).dps.single
                    total     = total + dps
                    if score.melee(member, query) then
                        local buffs = { table.unpack(member.buffs or {}) }
                        table.insert(buffs, spell.aura)
                        local with    = setmetatable({ buffs = buffs }, { __index = member })
                        local without = {}
                        for _, held in ipairs(member.buffs or {}) do
                            if held ~= spell.aura then
                                table.insert(without, held)
                            end
                        end
                        local bare = score.capability(setmetatable({ buffs = without }, { __index = member }), query).dps.single
                        table.insert(rows, { world = member.world, added = score.capability(with, query).dps.single - bare })
                    end
                end
            end
            for _, row in ipairs(rows) do
                table.insert(found, { world = row.world, radius = spell.radius or 0, rate = worth.value * row.added / math.max(total, 1e-9) })
            end
        end
    end
    return found
end

local function auras(snap, query, slots, worth, shelter)
    local found  = {}
    local active = {}
    local plan   = require("brain.policies.sweep").posted(snap)
    for _, name in ipairs(snap.buffs or {}) do
        active[name] = true
    end
    for name, slot in pairs(slots) do
        local spell = magic.spells[name]
        local guards = spell ~= nil and spell.aura ~= nil and ((magic.spells[spell.aura] or {}).boost or {}).damage_derate ~= nil
        if spell ~= nil and spell.aura ~= nil and guards == shelter and active[name] == nil and combat.ready(snap, name) and combat.can_cast(snap) and (spell.mp or 0) <= recovery.free(snap) then
            local counted = false
            for _, wanted in ipairs(plan ~= nil and plan.buffs or {}) do
                counted = counted or wanted == spell.aura
            end
            -- An aura a crewmate's plan for its area cast counts on is kept for that cast while the mobs still gather
            -- (policies.sweep), and laid once they have, where I stand: the caster brings its pack into its reach, as
            -- a healer walked into the pack is struck (user 12-01). With no plan yet it is kept while the cast comes
            -- back before the aura would (policies.sweep keeps).
            local vanguard = party.vanguard(snap, query)
            local caster   = vanguard ~= nil and {
                spells = vanguard.spells,
                left = vanguard.buff_left,
                max_mp = vanguard.self.max_mp,
                mp = vanguard.self.mp,
                hp = vanguard.self.hp,
                ghost = vanguard.self.ghost,
                off = vanguard.sweep_off,
                map = vanguard.world.map,
            } or nil
            local kept     = counted == false and ((magic.spells[spell.aura] or {}).boost or {}).skill_damage_rate ~= nil and
            require("brain.policies.sweep").keeps(snap, query, caster, spell.delay or 0)
            if (counted == false and kept == false) or (counted and plan.stage ~= "gather" and plan.stage ~= "curse") then
                local entry = {
                    self = true,
                    slot = slot,
                    key = name,
                    buff = name,
                    cost = spell.mp or 0,
                    value = M.aura(snap, query, name, worth),
                }
                table.insert(found, entry)
            end
        end
    end
    return found
end

-- 공력주입 gives a crewmate all the mana I hold, whatever room its bar has, and a dose and a 공력증강 bring mine back
-- (spells 4010, 4002). A 공력증강 fills the bar from whatever is left in it, so the mana I hold when I cast one is
-- thrown away: poured first, it is the crewmate's for one cast of mine and the doses that make the 공력증강 castable
-- from an empty bar (user 11-25: I charge soon anyway, so what is left goes to the striker). The pour is that first
-- step of a charge (restore.guarded), and ahead of one it also costs the part of a charge it brings forward, the more
-- the fuller my bar, and the death the charge risks where I stand. Three 진선 threw away a median 56,923 mana at each of
-- their eight 공력증강 a minute beside a 검황 of 1,516 that drank 131 doses in 72 minutes, and a 도사 of 65 a median 134
-- twelve times a minute beside a warrior that drank 73 in 24 (offline profile wppp, run 20261124-114421, and WA+PO, run
-- 20261124-154735); priced at a whole charge whenever it was cast, the pour was worth 247,872 at the 검황's bar at a
-- twentieth and nothing at its half, lost to every heal and was never cast (brain unit probe 11-25).
-- It is worth the mana the crewmate takes at what that mana costs it to drink back (value.drunk), by the chance it
-- would have drunk it: a pour costs me the doses of its 공력증강 whatever it gives, and mana poured into a bar that
-- would have lasted to the next pour spares no dose. When the next pour comes is nobody's to tell (user 11-25), so it
-- is taken as anywhere in the life of the bar, and the chance is the share of the bar that is empty. Counted whole, a
-- 검황 was poured at a median 1,396 of its 1,516 mana, 240 at a time, and a warrior of 63 at 777 of 1,107, 134 at a
-- time, a hundred pours in 24 minutes (offline profile wppp and WA+PO, run 20261124-182036). A strike that spends all
-- its mana burns a pour at once, so a 필살검무 rogue is poured nothing (user 11-18, 11-25), and a crewmate that knows
-- 공력증강 fills its own bar (user 11-21: 공력주입 on a crewmate with 공력증강 is a bug). The cast takes the place of
-- the best other cast I have (displaced), and none is made while a crewmate could die within it.
local function pours(snap, query, slots, worth, ahead, displaced)
    local found   = {}
    local charge  = combat.buffs(snap).charge
    local spells  = recovery.spells(snap).charge
    local learned = nil
    for name, slot in pairs(slots) do
        local spell = magic.spells[name]
        if spell ~= nil and spell.role == "TRANSFER" then
            learned = { name = name, slot = slot }
        end
    end
    local mp    = snap.self.mp or 0
    local doses = recovery.doses(snap, "mp")
    local dose  = doses[1]
    if learned == nil or charge == nil or spells == nil or charge.chance <= 0 or mp <= 0 or dose == nil or combat.can_cast(snap) == false then
        return found
    end
    local cast = combat.cast(snap) / 1000
    local sips = math.ceil(spells.mp / math.max(dose.amount, 1)) / charge.chance
    local cost = (displaced or cast * worth.value) + sips * value.dosed(snap, query, worth, dose) + escort.margin(snap, query) * value.spend(snap, query, nil)
    if ahead then
        local mend  = recovery.heal(snap)
        local back  = mend ~= nil and mend.hp > 0 and charge.cost / mend.hp or 0
        local whole = (1 / charge.chance + back) * cast * worth.value
        cost        = cost + mp / math.max(snap.self.max_mp or 0, 1) * whole + recovery.exposure(snap, query) * party.death(snap, query, snap, worth)
    end
    for _, member in ipairs(party.members(snap)) do
        local hp = member.self.hp or 0
        if member.self.ghost == false and hp > 0 and query.ally(member.self.name) ~= nil and combat.pressure(snap, member, combat.cast(snap)) >= hp then
            cost = cost + party.death(snap, query, member, worth)
        end
    end
    -- The pour leaves me no mana for my guard (금강불체), so the guard the mobs beside me make worth casting once the one
    -- on me runs out is lost with it: left out, a 진선 under its guard with 0.9s left and two 흉노 beside it poured its
    -- bar into its 검성, could not guard again as the guard ran out and died 1.5s later (online 20261202-110745,
    -- 230.4-231.9s).
    local guarding = require("brain.tasks.guard").worth(recovery.unguarded(snap), query, nil)
    if guarding ~= nil and guarding > 0 then
        cost = cost + guarding
    end
    for _, member in ipairs(party.members(snap)) do
        local ally = query.ally(member.self.name)
        if ally ~= nil and ally.oid ~= nil and member.self.ghost == false and member.world.map == snap.world.map and recovery.spells(member).charge == nil and recovery.draining(member) == false then
            local top   = math.max(member.self.max_mp or 0, 1)
            local room  = math.max(0, top - (member.self.mp or 0))
            local given = math.min(mp, room)
            local gain  = given * room / top * value.drunk(snap, query, worth, member)
            if gain > cost then
                table.insert(found, {
                    oid   = ally.oid,
                    slot  = learned.slot,
                    key   = learned.name,
                    cost  = mp,
                    given = given,
                    value = gain - cost,
                })
            end
        end
    end
    return found
end

local function transfers(snap, query, slots, worth)
    return pours(snap, query, slots, worth, true, nil)
end

-- A curse on the mob a crewmate fights goes ahead of the heal that crewmate is due when that order does more: either way
-- round both are cast, and cast first the curse makes the crewmate's strikes better for that cast (sooner) while the
-- heal comes a cast later, after the blows the crewmate takes meanwhile (mends), so the heal goes first the more it is
-- needed now, and an urgent one never waits. That order's worth (lead) weighs the curse against the heal and the rest
-- (worth), while among the debuffs each keeps its own: lent the heal's, 저주 beat 마비 beside a warrior beset at a fifth
-- of its hp (brain unit test, a mage holds a mob off its warrior beset on four sides). Weighed apart, 혼마술 lost to
-- 생명의기원 whenever the warrior fell under 80%, and 86 of 241 kills had none (online 20261122-183913; user 11-23: with
-- the striker in no danger, 혼마술 first and the heal next).
local function curse_first(snap, query, curse, healed)
    local ally = query.ally(curse.fighter.self.name)
    local best = nil
    for _, heal in ipairs(healed) do
        if ally ~= nil and heal.oid == ally.oid and heal.key ~= nil and (best == nil or heal.value > best.value) then
            best = heal
        end
    end
    if best == nil or best.urgent == true or curse.value <= 0 then
        return nil
    end
    local options = combat.options(snap, {})
    local mob     = value.targets(snap)[curse.oid]
    for pooled, casts in pairs({ [false] = options.heal, [true] = options.group }) do
        for _, heal in ipairs(casts) do
            if heal.name == best.key then
                local later = M.mends(snap, query, curse.fighter, combat.cast(snap), heal, pooled) - heal.mp * value.spend(snap, query, mob) + curse.sooner
                return later > best.value and later or nil
            end
        end
    end
    return nil
end

local function listed(snap, query)
    if plans[snap] ~= nil then
        return plans[snap]
    end
    local all = {}
    if snap.self.ghost == false then
        local slots   = {}
        local grouped = #party.members(snap) > 0
        for _, learned in ipairs(snap.spells or {}) do
            slots[learned.name] = learned.slot
        end
        local worth           = value.baseline(snap, query)
        local debuffed, curse = debuffs(snap, query, slots, worth)
        local healed          = grouped and heals(snap, query, slots, worth) or {}
        for _, candidate in ipairs(debuffed) do
            if candidate.fighter ~= nil then
                candidate.lead = curse_first(snap, query, candidate, healed)
            end
        end
        for group, candidates in pairs({ heal = healed,
            debuff = debuffed, curse = curse, ward = grouped and wards(snap, query, slots, worth) or {},
            aura = auras(snap, query, slots, worth, false),
            shelter = auras(snap, query, slots, worth, true),
            taunt = grouped and taunts(snap, query, slots, worth) or {},
            transfer = grouped and transfers(snap, query, slots, worth) or {} }) do
            for _, candidate in ipairs(candidates) do
                candidate.group = group
                table.insert(all, candidate)
            end
        end
    end
    plans[snap] = all
    return all
end

local function best_of(snap, query, accept)
    local best = nil
    for _, candidate in ipairs(listed(snap, query)) do
        if accept(candidate) and (best == nil or candidate.value > best.value) then
            best = candidate
        end
    end
    return best
end

local function action_of(snap, found)
    if found.walk ~= nil then
        return {
            kind = ACTION.MOVE,
            dest = { map = snap.world.map, x = found.walk.x, y = found.walk.y, range = found.reach or arrival() },
        }
    end
    if found.self then
        return { kind = ACTION.CAST, slot = found.slot, key = found.key, ward = found.ward, buff = found.buff }
    end
    return {
        kind     = ACTION.ATTACK,
        oid      = found.oid,
        key      = found.key,
        ward     = found.ward,
        debuff   = found.debuff,
        ticks    = found.ticks,
        maneuver = { kind = MANEUVER.CAST, slot = found.slot, self = false, cost = found.cost },
    }
end

local function urgent(candidate)
    return candidate.urgent == true
end

local function gainful(candidate)
    return candidate.value > 0
end

function M.urgent(snap, query)
    local found = best_of(snap, query, urgent)
    return found ~= nil and action_of(snap, found) or nil
end

-- The part of a heal that keeps a crewmate alive: the death it spares within the casts a heal is weighed in and the
-- leave its shortfall would force (rest.mend), without what the healed hp makes in strikes. My own step of a plan
-- gives way to a heal for that part alone (trees.main; user 11-15: step aside first unless a crewmate or I could die):
-- weighed whole, poisoning kept a mage off its step for 38s (online 20261115-120942), and with only the heals that save
-- a death within one cast, a poet stepped on beside its warrior at a tenth of its hp under two skeletons (brain unit test).
local function saving(snap, query)
    local found = nil
    for _, candidate in ipairs(listed(snap, query)) do
        if (candidate.averted or 0) > 0 and (found == nil or candidate.averted > found.averted) then
            found = candidate
        end
    end
    return found
end

function M.save(snap, query)
    local found = saving(snap, query)
    return found ~= nil and action_of(snap, found) or nil
end

function M.saved(snap, query)
    local found = saving(snap, query)
    return found ~= nil and found.averted or nil
end

-- The pour that goes before the 공력증강 I am about to cast: what is left in my bar to the crewmate it is worth most
-- to (pours).
function M.pour(snap, query)
    if snap.self.ghost or #party.members(snap) == 0 then
        return nil
    end
    local slots = {}
    for _, learned in ipairs(snap.spells or {}) do
        slots[learned.name] = learned.slot
    end
    local other = best_of(snap, query, function(candidate)
        return candidate.group ~= "transfer" and candidate.value > 0
    end)
    local best  = nil
    for _, candidate in ipairs(pours(snap, query, slots, value.baseline(snap, query), false,
        other ~= nil and math.max(other.value, other.lead or other.value) or 0)) do
        if best == nil or candidate.value > best.value then
            best = candidate
        end
    end
    return best ~= nil and action_of(snap, best) or nil
end

function M.offer(group)
    return function(snap, query)
        local found = best_of(snap, query, function(candidate)
            return candidate.group == group and gainful(candidate)
        end)
        return found ~= nil and action_of(snap, found) or nil
    end
end

function M.worth(group)
    return function(snap, query)
        local found = best_of(snap, query, function(candidate)
            return group == "urgent" and urgent(candidate) or (candidate.group == group and gainful(candidate))
        end)
        return found ~= nil and math.max(found.value, found.lead or found.value) or nil
    end
end

function M.valued(group)
    return function(snap, query)
        local found = best_of(snap, query, function(candidate)
            return candidate.group == group and gainful(candidate)
        end)
        return found ~= nil and found.value or nil
    end
end

function M.led(group)
    return function(snap, query)
        local found = best_of(snap, query, function(candidate)
            return candidate.group == group and gainful(candidate)
        end)
        return found ~= nil and found.lead or nil
    end
end

function M.first(group)
    local offer, led = M.offer(group), M.led(group)
    return function(snap, query)
        return led(snap, query) ~= nil and offer(snap, query) or nil
    end
end

function M.wanted(snap, query)
    return best_of(snap, query, gainful) ~= nil
end

function M.value(snap, query)
    return best_of(snap, query, gainful).value
end

function M.fueling(snap, query, mob)
    return value.fuel(snap, query, snap, party.members(snap), mob)
end

-- Out of a fight a cast on a crewmate is the strike at my prey I do not make in that cast, worth its share of the
-- kill net of its mana and the aggro it holds and takes (net). Ordered before the hunt and weighed alone, every heal
-- worth more than nothing came first: a rogue with no mana kept back cast 동해의기원 4,890 times and its trio
-- killed 760 -> 120 (offline profile trio, run 01:48). Under blows the strike back is weighed beside the heal
-- already (fight weigh), so this counts out of a fight only.
local forgone = setmetatable({}, { __mode = "k" })

function M.forgone(snap, query)
    if forgone[snap] == nil then
        local plan  = party.plan(snap, query)
        local names = nil
        for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
            if floor.map == snap.world.map then
                names = floor.targets
            end
        end
        local found = names ~= nil and require("brain.tasks.field").target(snap, query, names) or nil
        forgone[snap] = found ~= nil and math.max(0, M.net(snap, query, found)) or 0
    end
    return forgone[snap]
end

function M.spared(group, measure)
    local worth = measure or M.worth(group)
    return function(snap, query)
        local found = worth(snap, query)
        return found ~= nil and found - M.forgone(snap, query) or nil
    end
end

-- A strike is worth its share of the kill and what ending the mob spares the crewmates it strikes (relief), less what
-- its mana would heal into a crewmate that turns hp into damage and the aggro it takes off the vanguard
-- (battle.stolen), wherever I strike from: freeing a walled crewmate, clearing my own way, hunting or striking back.
-- Left unpriced on a rescue, a poet sent to save a rogue cast 화염주 five tiles from its 건곤대나이 warrior at 1644 hp
-- (offline profile trio rooted seed 2, 516.8s, 7 of 25 rescue 화염주 beside such a warrior, run 21:55). Priced apart,
-- the hunt let a poet strike whatever aggro it took and a heal was weighed against a strike that left it out (user
-- 11-20: a poet's strike is worth its share beside its striker's, less the aggro it takes off it).
function M.net(snap, query, found)
    return battle.marginal(snap, found) + M.relief(snap, query, found.mob, M.shortened(snap, query, found.mob, found.choice.damage),
        M.shortened(snap, query, found.mob, math.huge)) - (found.choice.mp or 0) * M.fueling(snap, query, found.mob) - battle.stolen(snap, query, found.mob, found.choice)
end

M.applied = applied

return M
