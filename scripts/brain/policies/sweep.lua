local data   = require("brain.data.combat")
local magic  = require("brain.data.spells")
local combat = require("brain.policies.combat")
local party  = require("brain.policies.party")
local value  = require("brain.policies.value")

-- A cast made of hp that strikes every mob in its reach and comes back once in minutes (포효검황, 혈겁만파) is worth
-- the mobs it strikes, so the one that casts it plans it for its crew: the mobs of the floor are drawn into its reach
-- first, the crew fills the caster's bar, the buffs that raise it are laid, and then it is cast (user 11-30: the caster
-- makes the plan and the others move by it; with the buffs it ends twenty mobs at once, without them it still gathers
-- and casts). The plan is posted with the caster's profile and made anew at each of its decisions, so it is gone as
-- soon as the caster no longer makes it, and nobody waits on a plan that is not posted.

local M = {}

-- The plan is off until it holds on the scenes the online floor gives it: a door mobs bar as I step in, a bar that
-- holds less than the cast and its buff take, and the cast still cooling (user 12-01). On, it took 12% to 19% of a
-- 검성's decisions in three of nine runs, and those three made 1.0 to 6.5 백호참 and 0.9 to 1.5 kills a minute against
-- 12.4 to 26.8 and 5.2 to 9.5 in the others; in the last of them the 검성 lay fallen 62% of its time on the floor and
-- planned 25% of it (online 20261130-104800 to 145608). The unit test turns it on to keep its rules checked.
M.on = false

local plans    = setmetatable({}, { __mode = "k" })
local declines = setmetatable({}, { __mode = "k" })

local function amount(found, me)
    if type(found) == "function" then
        return found(me)
    end
    return found or 0
end

local function inside(spell, at, mob)
    if mob.x == nil or at.x == nil then
        return false
    elseif spell.sight == true then
        return math.abs(mob.x - at.x) <= data.sight.x and math.abs(mob.y - at.y) <= data.sight.y
    end
    return math.abs(mob.x - at.x) <= spell.box.x and math.abs(mob.y - at.y) <= spell.box.y
end

-- The buffs that would be on me as I cast: my own that raise a cast and are ready beside it, and the aura of a
-- crewmate on my floor that holds it or has it ready. My own counts while my bar can hold it with the cast and I have
-- the mana or a dose to drink for it: counted by the mana of the moment, a 검성 that had spent 440 on its buffs and
-- 400 on 백열장 dropped 진백호령 from its plan and cast 포효검황 without it, ending 6 of 19 흉노 (offline staged scene,
-- profile w4pp seed 6, 2.8s).
local function raised(snap, spell)
    local names = {}
    local held  = {}
    for _, name in ipairs(snap.buffs or {}) do
        held[name] = true
    end
    local me = { hp = snap.self.max_hp, mp = snap.self.mp or 0, max_mp = snap.self.max_mp or 0 }
    for _, learned in ipairs(snap.spells or {}) do
        local buff = magic.spells[learned.name]
        if buff ~= nil and buff.role == "BUFF" and buff.self == true and buff.aura == nil and ((buff.boost or {}).skill_damage_rate or 0) > 0 and held[learned.name] == nil and
            combat.ready(snap, learned.name) and (snap.self.max_mp or 0) >= amount(buff.mp, me) + amount(spell.mp, me) and
            ((snap.self.mp or 0) >= amount(buff.mp, me) + amount(spell.mp, me) or #require("brain.policies.recovery").doses(snap, "mp") > 0) then
            table.insert(names, learned.name)
        end
    end
    for _, member in ipairs(party.members(snap)) do
        local on = {}
        for _, name in ipairs(member.buffs or {}) do
            on[name] = true
        end
        for _, learned in ipairs(member.self.ghost == false and member.world.map == snap.world.map and member.spells or {}) do
            local buff  = magic.spells[learned.name]
            local aura  = buff ~= nil and buff.aura or nil
            local boost = aura ~= nil and (magic.spells[aura] or {}).boost or {}
            if aura ~= nil and (boost.skill_damage_rate or 0) > 0 and held[aura] == nil and (on[learned.name] ~= nil or ((member.buff_left or {})[learned.name] or 0) <= 0) then
                held[aura] = true
                table.insert(names, aura)
            end
        end
    end
    return names
end

local function listed(snap, query)
    local found = {}
    local me    = { hp = snap.self.hp, mp = snap.self.mp or 0, max_mp = snap.self.max_mp or 0 }
    for _, learned in ipairs(snap.spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "AREA" and spell.hp_spend ~= nil and (spell.sight == true or spell.box ~= nil) and type(spell.delay) == "number" and spell.delay > 0 and
            combat.ready(snap, learned.name) and (snap.self.max_mp or 0) >= amount(spell.mp, me) and
            ((snap.self.mp or 0) >= amount(spell.mp, me) or #require("brain.policies.recovery").doses(snap, "mp") > 0) then
            table.insert(found, { name = learned.name, slot = learned.slot, spell = spell, mp = amount(spell.mp, me) })
        end
    end
    return found
end

-- What the cast is worth on a set of mobs is the time it takes off the crew's hunt: the share of each it deals, no
-- more than the mob has left, of the time the crew takes a mob of this floor in, its walk to it with it (plan floor
-- kills). Priced by the damage the crew deals a second with its swings and spells alone, a 검성 and two 진선 on
-- 흉노족4 saw 270s taken off by each 흉노평민 they end in under 4s (brain unit probe).
local function weigh(snap, query, cast)
    local plan    = party.plan(snap, query)
    local hunted  = {}
    local total   = 0
    local density = 0
    local kills   = 0
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        if floor.map == snap.world.map then
            for _, name in ipairs(floor.targets or {}) do
                hunted[name] = true
            end
            total, density, kills = floor.mobs or 0, floor.density or 0, floor.kills or 0
        end
    end
    if kills <= 0 then
        return nil
    end
    local buffs = { table.unpack(snap.buffs or {}) }
    local added = raised(snap, cast.spell)
    for _, name in ipairs(added) do
        table.insert(buffs, name)
    end
    local full    = setmetatable({ self = setmetatable({ hp = snap.self.max_hp }, { __index = snap.self }), buffs = buffs }, { __index = snap })
    -- The cast is physical, so a mob takes it by its defense, and one that bears my crew's curse takes far more of it:
    -- a 검성's 포효검황 from its full bar with 진백호령 and 파력무참 deals a 흉노 of 2,000,000 hp 1,628,019, and one
    -- under 혼마술 3,121,173 (server life::calculate_damage, defense -70 and -20). So each mob is weighed as it stands,
    -- cursed or not, and again as it would be with the curse my crew can lay.
    local crew    = require("brain.policies.escort").backing(snap, query)
    local assist  = crew ~= nil and crew.assist or nil
    local casters = 0
    for _, member in ipairs(party.members(snap)) do
        local able = false
        for _, learned in ipairs(member.self.ghost == false and member.world.map == snap.world.map and member.spells or {}) do
            local spell = magic.spells[learned.name]
            able        = able or (spell ~= nil and spell.role == "DEBUFF" and spell.stats ~= nil and type(spell.mp or 0) == "number" and (spell.mp or 0) <= (member.self.mp or 0))
        end
        casters = casters + (able and 1 or 0)
    end
    local dealt = {}
    local function struck(mob, cursed)
        local applied = combat.marks(snap, mob.oid)
        local names   = {}
        for name in pairs(applied) do
            table.insert(names, name)
        end
        table.sort(names)
        local key = mob.name .. "|" .. table.concat(names, ",") .. "|" .. tostring(cursed)
        if dealt[key] == nil then
            dealt[key] = 0
            local weak = combat.debuffs(snap, setmetatable({ applied = applied, assist = cursed and assist or nil }, { __index = mob }))
            for _, option in ipairs(combat.options(full, combat.exposed(mob, weak), 0).offense) do
                if option.name == cast.name then
                    dealt[key] = option.damage
                end
            end
        end
        return math.min(dealt[key], (mob.hp or 0) * (mob.ratio or 1)) / math.max(mob.hp or 0, 1) / kills
    end
    local function strikes(mob)
        return struck(mob, false)
    end
    -- The mobs in my sight that come for me are in my reach by their own walk, each at its time, so the cast waits
    -- for as many of them as pays: every mob is worth the time the cast takes off it, the wait is the time the last
    -- of them takes to come, and the number taken is the one that leaves the most (user 11-30: 31 mobs in 60s are
    -- worth no more than 25 in 15s, 21 in 3s less than those 25, and 3 at once far less than either). Taken one mob
    -- at a time, a pack that is far off would be left for its first mob's walk, so the whole line is weighed. With
    -- every mob of the floor priced at one walk alike, a 검성 on 흉노족4 planned 62s of gathering for 31 mobs (brain
    -- unit probe).
    local rows              = {}
    local outer, goals      = {}, {}
    local seen, each, known = 0, 0, 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and (hunted[mob.name] or combat.seeks(mob)) and strikes(mob) > 0 then
            seen  = seen + (hunted[mob.name] and 1 or 0)
            each  = each + strikes(mob)
            known = known + 1
            if inside(cast.spell, snap.world, mob) then
                table.insert(rows, { mob = mob, at = 0 })
            elseif combat.seeks(mob) and (mob.speed or 0) > 0 then
                table.insert(outer, mob)
                table.insert(goals, { x = mob.x, y = mob.y, range = 1 })
            end
        end
    end
    -- A mob comes by the way there is for it, round the walls and the mobs that stand between us: counted by the
    -- tiles between, a 검성 waited 17s on one or two 흉노 three quarters of a second off that the 14 about it kept
    -- out (online 20261130-081231, 08:13:49-08:14:06).
    local walks = #goals > 0 and query.steps ~= nil and query.steps(snap.world.map, snap.world.x, snap.world.y, goals, nil, true) or {}
    for index, mob in ipairs(outer) do
        if walks[index] ~= false then
            local gap   = math.max(0, math.abs(mob.x - snap.world.x) - (cast.spell.sight == true and data.sight.x or cast.spell.box.x)) +
                math.max(0, math.abs(mob.y - snap.world.y) - (cast.spell.sight == true and data.sight.y or cast.spell.box.y))
            local round = type(walks[index]) == "number" and math.max(0, walks[index] + 1 - math.abs(mob.x - snap.world.x) - math.abs(mob.y - snap.world.y)) or 0
            table.insert(rows, { mob = mob, at = (gap + round) * mob.speed })
        end
    end
    local window = combat.cast(snap)
    -- The cast comes back a delay after it is made, so every second it is put off puts the next one off as well:
    -- that share of what it is worth is lost with the wait. Left out, a 검성 with 20 흉노 about it waited 0.75s for
    -- each one more that walked into its sight, one every few seconds, and had not cast 40s on (offline staged scene,
    -- profile w4pp seed 6, 7.2-40s).
    local function kept(wait)
        return math.max(0, 1 - wait / cast.spell.delay)
    end
    each = known > 0 and each / known or 1 / kills
    table.sort(rows, function(left, right)
        return left.at < right.at or (left.at == right.at and left.mob.oid < right.mob.oid)
    end)
    local caught, coming = {}, {}
    local saved, sum     = 0, 0
    local taken, most    = 0, 0
    for index, row in ipairs(rows) do
        sum = sum + strikes(row.mob)
        if row.at <= 0 then
            saved = saved + strikes(row.mob)
        end
        if sum * kept(row.at / 1000) - row.at / 1000 > most or row.at <= 0 then
            taken, most = index, sum * kept(row.at / 1000) - row.at / 1000
        end
    end
    local wait = 0
    for index = 1, taken do
        local row = rows[index]
        wait      = math.max(wait, row.at)
        table.insert(row.at <= 0 and caught or coming, row.mob.oid)
    end
    -- The curse is laid a mob a cast, by each of my crew that knows it, so the mobs the cast is for are cursed in the
    -- time that takes, and it waits for them while what they add is worth that wait and what the blows take of it
    -- meanwhile: each is posted with what its curse adds, for my crew to lay first (tasks.aid). Cast as the mobs
    -- stood, a 검성 ended 11 of 20 흉노 with 포효검황, the nine its 진선 had cursed among them, and the rest stood
    -- until its 혈겁만파 (offline staged scene, profile w4pp seed 6, 7.2-7.7s; user 11-30: the curse goes in the plan).
    local curse, owed, added_by = nil, 0, 0
    for index = 1, casters > 0 and taken or 0 do
        local mob  = rows[index].mob
        local more = struck(mob, true) - strikes(mob)
        if more > 0 then
            curse                    = curse or {}
            curse[tostring(mob.oid)] = more
            owed, added_by           = owed + 1, added_by + more
        end
    end
    local laying = owed > 0 and math.ceil(owed / casters) * window or 0
    if curse ~= nil and added_by * kept(laying / 1000) - most * (1 - kept(laying / 1000)) - laying / 1000 <= 0 then
        curse = nil
    end
    -- The mobs of the floor I do not see come into my sight as I walk on, at my own pace: a mob I have struck keeps me
    -- for its target while I am on its floor (the server's ai forgets an attacker only when it leaves the map or
    -- dies), so I need not walk at the pace of those that follow (user 11-30: struck with 백열장 they are mine, and I
    -- move as I like). A screen further shows what the floor's density puts on it, no more than the floor has left,
    -- and the walk there is worth taking while those are worth more than it.
    local search = nil
    local shift  = 2 * data.sight.x + 1
    local found  = math.min(math.max(0, total - seen), density * shift * (2 * data.sight.y + 1))
    local roam   = shift * (snap.pace.step or data.walk) / 1000
    -- The walk for more is for one no mob strikes: with mobs beside me they bar my steps, and what I hold is cast
    -- where I stand (user 11-30: barred while gathering, I cast or wait there, and clear no way). Walked for with 19
    -- 흉노 about it, a 검성's every step was barred, its plan gave way to the fight at each, and it never cast
    -- (offline staged scene, profile w4pp seed 6, 3.2-14.8s).
    if (most + found * each) * kept(roam) - roam > most then
        -- There is a walk to take only while the floor has a place I have not looked at (floor.spawn_area): asked by
        -- the mobs it should hold alone, the walk would go on for those ended or gone elsewhere.
        local step = require("brain.tasks.floor").spawn_area(snap, query)
        if step ~= nil and step.kind == ACTION.MOVE then
            search = { count = found, time = roam * 1000 }
        end
    end
    return {
        spell  = cast.name,
        slot   = cast.slot,
        mp     = cast.mp,
        caught = caught,
        coming = coming,
        more   = #coming,
        search = search,
        buffs  = added,
        curse  = curse,
        laying = curse ~= nil and math.ceil((#caught + #coming) / casters) * window or 0,
        saved  = saved,
        later  = (search ~= nil and (most + found * each) * kept(roam) - roam or most) + (curse ~= nil and added_by * kept(laying / 1000) - laying / 1000 or 0),
        usual  = math.min(total, density * shift * (2 * data.sight.y + 1)) / kills,
        whole  = total / kills,
        wait   = wait,
    }
end

-- The plan of the one that fronts its crew on a floor it hunts, with its crew about it: the cast worth most once the
-- mobs it can still draw are in its reach. Its stage is what is still to come before the cast: the mobs (gather),
-- then my bar and the buffs (fill), then nothing (cast).
function M.plan(snap, query)
    if M.on == false then
        return nil
    elseif plans[snap] ~= nil then
        return plans[snap] or nil
    end
    local best = nil
    local held = party.plan(snap, query)
    local here = false
    for _, floor in ipairs(held ~= nil and held.floors or {}) do
        here = here or floor.map == snap.world.map
    end
    -- A plan given up on a floor as too small is taken again there once the mobs it can gather are worth more than
    -- the floor shows me at any time, the very measure it was given up by: given up for the whole floor, a 검성 barred
    -- by the first 흉노 at the door dropped its plan a second after it began and its fight cast 포효검황 with no
    -- 진백호령 (online 20261130-124316, 59-74s), and kept for a barred gathering whatever its size, it cast 포효검황
    -- at two 흉노 2.6s after stepping on the floor, the other seven 14 to 21 tiles off (online 20261130-143821, 23.3s).
    local given = snap.record.memory.sweep_off == snap.world.map
    if snap.self.ghost == false and snap.world.x ~= nil and here and snap.record.memory.rising ~= true and (#(snap.party or {}) == 0 or party.fronts(snap, query)) then
        local rate = value.baseline(snap, query).value
        for _, cast in ipairs(listed(snap, query)) do
            local found = weigh(snap, query, cast)
            -- The plan stands from the first mob I see on a floor that holds more than it shows me at any time, so
            -- that mob is drawn and not fought (user 11-30: the plan runs from the moment I step on the floor). Begun
            -- only once the mobs in my sight were worth that much, a 검성 fought its first two to six 흉노 with
            -- 쇄혼비무 from 34% of its hp for 13s, began with seven at 28% and fled at 7% five seconds on (online
            -- 20261130-102719, 70.9-88.4s). Once begun it holds until its cast is made (tasks.sweep), with the cast
            -- it began with.
            local begun = snap.record.memory.sweeping
            local taken = begun == cast.name or (begun == nil and found ~= nil and found.whole > found.usual and (given == false or found.saved > found.usual))
            if found ~= nil and (#found.caught > 0 or found.more > 0 or found.search ~= nil) and taken and (best == nil or found.later > best.later) then
                best = found
            end
        end
        if best ~= nil then
            -- The bar is waited for while the heals bring more than the blows take, no longer than they would take to
            -- fill all of it, and a crewmate's aura for as long as its walk to me and a cast take, both from when the
            -- gathering ended: past that I cast with what I have, so nothing is waited for without end.
            local escort = require("brain.policies.escort")
            local window = combat.cast(snap)
            local since  = snap.record.memory.sweep or snap.now or 0
            local net    = escort.healing(snap, query) - combat.pressure(snap, snap, window) / window * 1000
            local mended = (snap.self.hp or 0) < (snap.self.max_hp or 0) and net > 0 and (snap.now or 0) - since <= (snap.self.max_hp or 0) / net * 1000
            local due    = false
            for _, member in ipairs(party.members(snap)) do
                for _, learned in ipairs(member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil and member.spells or {}) do
                    local buff = magic.spells[learned.name]
                    if buff ~= nil and buff.aura ~= nil then
                        for _, name in ipairs(best.buffs) do
                            local out = math.max(0, math.abs(member.world.x - snap.world.x) - (buff.radius or 0), math.abs(member.world.y - snap.world.y) - (buff.radius or 0))
                            due       = due or (name == buff.aura and (snap.now or 0) - since <= out * (snap.pace.step or data.walk) + 2 * window)
                        end
                    end
                end
            end
            -- My own buff for the cast lasts seconds, so once it is on there is nothing left to wait for: waiting
            -- for one more 흉노, a 검성 cast 혈겁만파 8.3s into the 10s of its 진백호령 (offline staged scene, 25.4-33.7s).
            local primed = false
            for _, name in ipairs(snap.buffs or {}) do
                local buff = magic.spells[name]
                primed     = primed or
                    (buff ~= nil and buff.role == "BUFF" and buff.self == true and buff.aura == nil and (buff.delay or 0) > 0 and ((buff.boost or {}).skill_damage_rate or 0) > 0)
            end
            -- The curses are waited for no longer than laying one on every mob of the cast takes, and come before
            -- the aura, which is on for 45s from when it is laid: laid as the gathering ended, a 진선's 파력무참 ran
            -- while the curses were still being laid (offline staged scene, 5.8s).
            local cursing = best.curse ~= nil and (snap.now or 0) - since <= best.laying + 2 * window
            best.stage    = primed and "cast" or
                (snap.record.memory.sweep == nil and (best.more > 0 or best.search ~= nil) and "gather" or (cursing and "curse" or ((mended or due) and "fill" or "cast")))
            best.worth    = best.later * rate
            best.at       = snap.now
            best.due      = (snap.now or 0) + best.wait
            best.spot     = { map = snap.world.map, x = snap.world.x, y = snap.world.y }
            -- A pack gathered to the end that is worth no more than the floor shows me at any time is not cast at:
            -- the cast comes once in minutes and is kept for the next floor, and I fight these as ever (user 11-30:
            -- three mobs are too little to cast it for). Cast at whatever had gathered, a 검성 that had ended 23 흉노
            -- with 포효검황 waited on its 혈겁만파 for the mobs that walked in one by one and struck nothing for 90s
            -- (offline staged scene, profile w4pp seed 6, 16-107s).
            if best.stage ~= "gather" and primed == false and best.saved <= best.usual then
                declines[snap] = true
                best           = nil
            end
        end
    end
    plans[snap] = best or false
    return best
end

function M.declined(snap)
    return declines[snap] == true
end

-- The plan a crewmate posted for my floor, the caster's world with it.
function M.posted(snap)
    for _, member in ipairs(party.members(snap)) do
        if member.sweep ~= nil and member.self.ghost == false and member.world.map == snap.world.map then
            return member.sweep, member
        end
    end
    return nil, nil
end

return M
