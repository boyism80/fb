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

-- The plan can be turned off for a run that weighs the fight without it. Its first form, a count of mobs and a share
-- of the bar fixed, took 12% to 19% of a 검성's decisions in three of nine runs, and those three made 1.0 to 6.5
-- 백호참 and 0.9 to 1.5 kills a minute against 12.4 to 26.8 and 5.2 to 9.5 in the others (online 20261130-104800 to
-- 145608); planned by its worth, ready before it draws a mob and gathering what its ground holds, it cast on every
-- floor-entry scene unshut (offline, profile w4pp, plan-only runs, seeds 6-15; user 12-01).
M.on = true

local plans = setmetatable({}, { __mode = "k" })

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
-- profile w4pp seed 6, 2.8s). Every one the crew knows is laid with the cast, so the cast is short while any of them
-- is cooling, and a plan begins only with each of them ready: one laid before the plan ends while the mobs gather and
-- leaves the pack drawn with no cast for it (user 12-01). Laid once the plan has begun, it is the plan's own.
local function raised(snap, spell)
    local names = {}
    local held  = {}
    local short = false
    local begun = snap.record.memory.sweeping ~= nil
    for _, name in ipairs(snap.buffs or {}) do
        held[name] = true
    end
    local me = { hp = snap.self.max_hp, mp = snap.self.mp or 0, max_mp = snap.self.max_mp or 0 }
    for _, learned in ipairs(snap.spells or {}) do
        local buff = magic.spells[learned.name]
        if buff ~= nil and buff.role == "BUFF" and buff.self == true and buff.aura == nil and ((buff.boost or {}).skill_damage_rate or 0) > 0 then
            if held[learned.name] then
                short = short or begun == false
            elseif combat.ready(snap, learned.name) and (snap.self.max_mp or 0) >= amount(buff.mp, me) + amount(spell.mp, me) and
                ((snap.self.mp or 0) >= amount(buff.mp, me) + amount(spell.mp, me) or #require("brain.policies.recovery").doses(snap, "mp") > 0) then
                table.insert(names, learned.name)
            else
                short = true
            end
        end
    end
    local auras = {}
    local order = {}
    for _, member in ipairs(party.members(snap)) do
        local on = {}
        for _, name in ipairs(member.buffs or {}) do
            on[name] = true
        end
        for _, learned in ipairs(member.self.ghost == false and member.world.map == snap.world.map and member.spells or {}) do
            local buff = magic.spells[learned.name]
            local aura = buff ~= nil and buff.aura or nil
            if aura ~= nil and (((magic.spells[aura] or {}).boost or {}).skill_damage_rate or 0) > 0 then
                local state = (held[aura] or on[learned.name]) and "laid" or ((member.buff_left or {})[learned.name] or 0) <= 0 and "ready" or "cooling"
                if auras[aura] == nil then
                    table.insert(order, aura)
                end
                if auras[aura] == nil or state == "ready" or (state == "laid" and auras[aura] == "cooling") then
                    auras[aura] = state
                end
            end
        end
    end
    for _, aura in ipairs(order) do
        local state = auras[aura]
        if state == "cooling" or (state == "laid" and begun == false) then
            short = true
        elseif held[aura] == nil then
            table.insert(names, aura)
        end
    end
    return names, short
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

local function lays(snap)
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
            for _, learned in ipairs(member.spells or {}) do
                local spell = magic.spells[learned.name]
                if spell ~= nil and spell.aura ~= nil and (((magic.spells[spell.aura] or {}).boost or {}).skill_damage_rate or 0) > 0 then
                    return member, spell
                end
            end
        end
    end
    return nil, nil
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
    -- The buffs that raise the cast are laid with it, every one the crew knows (user 12-01: 진백호령 and 파력무참 go with
    -- 포효검황 always), so a cast one of them is cooling for has no plan: planned on what was on, a 검성 drew 19 흉노
    -- about 흉노족5 for 37s with 파력무참 cooling and none of them its cast could end, and was shut in among 25 when it
    -- came back (online 20261201-101913).
    local buffs        = { table.unpack(snap.buffs or {}) }
    local added, short = raised(snap, cast.spell)
    if short then
        return nil
    end
    for _, name in ipairs(added) do
        table.insert(buffs, name)
    end
    -- The cast deals its share of my hp (포효검황 1.1 of it), so it is weighed from my full bar and scaled to the hp I
    -- cast at, which the plan picks below.
    local top     = math.max(snap.self.max_hp or 0, 1)
    local full    = setmetatable({ self = setmetatable({ hp = top }, { __index = snap.self }), buffs = buffs }, { __index = snap })
    -- Cast where I stand now, the crewmate's aura counts only while it is on me, as it reaches no farther than its
    -- tiles (spell 4018): counted wherever I stood, a 검성 shut in five tiles from its 진선 cast 포효검황 at five 흉노 with
    -- no 파력무참 on it and ended three (online 20261201-095247, 65.4s).
    local present = { table.unpack(snap.buffs or {}) }
    for _, name in ipairs(added) do
        if (magic.spells[name] or {}).role ~= "AURA" then
            table.insert(present, name)
        end
    end
    local here    = setmetatable({ buffs = present }, { __index = snap })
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
    local function raw(mob, cursed, now)
        local applied = combat.marks(snap, mob.oid)
        local names   = {}
        for name in pairs(applied) do
            table.insert(names, name)
        end
        table.sort(names)
        local key = mob.name .. "|" .. table.concat(names, ",") .. "|" .. tostring(cursed) .. "|" .. tostring(now == true)
        if dealt[key] == nil then
            dealt[key] = 0
            local weak = combat.debuffs(snap, setmetatable({ applied = applied, assist = cursed and assist or nil }, { __index = mob }))
            for _, option in ipairs(combat.options(now == true and here or full, combat.exposed(mob, weak), 0).offense) do
                if option.name == cast.name then
                    dealt[key] = option.damage
                end
            end
        end
        return dealt[key]
    end
    local aim = top
    local function struck(mob, cursed, hp)
        return math.min(raw(mob, cursed) * (hp or aim) / top, (mob.hp or 0) * (mob.ratio or 1)) / math.max(mob.hp or 0, 1) / kills
    end
    local function lethal(mob, cursed, now)
        return (now == true and raw(mob, cursed, true) or raw(mob, cursed) * aim / top) >= (mob.hp or 0) * (mob.ratio or 1)
    end
    local function strikes(mob, hp)
        return struck(mob, false, hp)
    end
    -- The mobs in my sight that come for me are in my reach by their own walk, each at its time, so the cast waits
    -- for as many of them as pays: every mob is worth the time the cast takes off it, the wait is the time the last
    -- of them takes to come, and the number taken is the one that leaves the most (user 11-30: 31 mobs in 60s are
    -- worth no more than 25 in 15s, 21 in 3s less than those 25, and 3 at once far less than either). Taken one mob
    -- at a time, a pack that is far off would be left for its first mob's walk, so the whole line is weighed. With
    -- every mob of the floor priced at one walk alike, a 검성 on 흉노족4 planned 62s of gathering for 31 mobs (brain
    -- unit probe).
    -- A mob of the floor that does not come for me yet comes once I strike it from afar (tasks.sweep tag), a cast's
    -- time later, so it is weighed as one that comes, drawn: drawn or not, its walk is weighed against what it adds
    -- (user 12-01: no fixed count of mobs).
    local battle  = require("brain.policies.battle")
    local dealtby = snap.record.memory.dealt or {}
    local draws   = false
    for _, learned in ipairs(snap.spells or {}) do
        local spell = magic.spells[learned.name]
        draws       = draws or (spell ~= nil and spell.role == "ATTACK" and spell.type == "TARGET" and type(spell.damage) == "number")
    end
    local rows              = {}
    local outer, goals      = {}, {}
    local seen, each, known = 0, 0, 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and (hunted[mob.name] or combat.seeks(mob)) and strikes(mob, top) > 0 then
            local drawn = dealtby[tostring(mob.oid)] == nil and battle.aim(snap, mob, snap) ~= "ME"
            seen        = seen + (hunted[mob.name] and 1 or 0)
            each        = each + strikes(mob, top)
            known       = known + 1
            if inside(cast.spell, snap.world, mob) then
                table.insert(rows, { mob = mob, at = 0, drawn = draws and drawn })
            elseif (mob.speed or 0) > 0 and ((combat.seeks(mob) and drawn == false) or (draws and hunted[mob.name] and drawn)) then
                table.insert(outer, { mob = mob, drawn = drawn })
                table.insert(goals, { x = mob.x, y = mob.y, range = 1 })
            end
        end
    end
    -- A mob comes by the way there is for it, round the walls and the mobs that stand between us: counted by the
    -- tiles between, a 검성 waited 17s on one or two 흉노 three quarters of a second off that the 14 about it kept
    -- out (online 20261130-081231, 08:13:49-08:14:06).
    local walks = #goals > 0 and query.steps ~= nil and query.steps(snap.world.map, snap.world.x, snap.world.y, goals, nil, true) or {}
    local window = combat.cast(snap)
    for index, entry in ipairs(outer) do
        local mob = entry.mob
        if walks[index] ~= false then
            local gap   = math.max(0, math.abs(mob.x - snap.world.x) - (cast.spell.sight == true and data.sight.x or cast.spell.box.x)) +
                math.max(0, math.abs(mob.y - snap.world.y) - (cast.spell.sight == true and data.sight.y or cast.spell.box.y))
            local round = type(walks[index]) == "number" and math.max(0, walks[index] + 1 - math.abs(mob.x - snap.world.x) - math.abs(mob.y - snap.world.y)) or 0
            table.insert(rows, { mob = mob, at = (gap + round) * mob.speed + (entry.drawn and window or 0), drawn = entry.drawn })
        end
    end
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
    -- The pack is no bigger than the ground about me holds: each mob that comes for me takes the tile it stands on and
    -- the four beside it, and on ground of my own that holds them all I am not shut in (kite.ground). A mob that would
    -- need more is not waited for (user 12-01: gathering is what shuts me in, so it stops by what is about me, not by a
    -- count of mobs).
    local ground, need, per = require("brain.tasks.kite").ground(snap, query)
    -- A wait is worth taking only while my crew holds its own: where the blows on all of us outrun the heals, each
    -- second of it costs hp the cast does not give back, so the pack is the one in my reach now and no curse is
    -- waited for. Waiting on 16 curses with 27 흉노 about the crew, four to six of them on the 검성, the 진선 laying
    -- them fell from its full bar in nine seconds, then its 검성, with 14 of them its cast would have ended at once
    -- (online 20261201-232734, 59-96s).
    local regen             = party.regained(snap, query)
    local strain            = combat.pressure(snap, snap, 1000)
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map then
            strain = strain + combat.pressure(snap, member, 1000)
        end
    end
    local losing = strain > regen
    local function line(hp, cursed)
        local sum, taken, most = 0, 0, 0
        for index, row in ipairs(rows) do
            if row.at > 0 and (losing or ground < per * index) then
                break
            end
            sum = sum + struck(row.mob, cursed, hp)
            if sum * kept(row.at / 1000) - row.at / 1000 > most or row.at <= 0 then
                taken, most = index, sum * kept(row.at / 1000) - row.at / 1000
            end
        end
        return taken, most
    end
    -- The hp I cast at is the one worth its wait: each mob is ended from the hp at which its share of the cast reaches
    -- its life, and the hp above mine comes at the rate my crew and I heal it, the cast put off meanwhile (user 12-01:
    -- no fixed share of the bar). A pack of cursed 흉노평민 is cast at less than one with a 흉노무사 in it, and a crew
    -- slow to heal waits less. The hp comes at what the heals leave over the blows I take meanwhile: waited for at the
    -- heals' rate alone, a 검성 kiting 10 to 20 흉노 at 86% to 98% of its bar held its 포효검황 for its full bar 24s, was
    -- shut in and fell (online 20261201-222427, 153-184s).
    local net   = regen - combat.pressure(snap, snap, 1000)
    local hp    = math.min(snap.self.hp or 0, top)
    -- The cast leaves me the bar less its spend, under the blows of the mobs about me: the death that risks is part of
    -- what the cast costs at that hp (aid.risk, party.death), so it is not cast from a thin bar into a pack.
    local rate  = value.baseline(snap, query).value
    local dying = rate > 0 and party.death(snap, query, snap, value.baseline(snap, query)) / rate or 0
    local aid   = require("brain.tasks.aid")
    local function exposed(level)
        local spend = amount(cast.spell.hp_spend, { hp = level, mp = snap.self.mp or 0, max_mp = snap.self.max_mp or 0 })
        return math.max(0, aid.risk(snap, snap, level - spend) - aid.risk(snap, snap, level)) * dying
    end
    local levels = { hp, top }
    for _, row in ipairs(rows) do
        for _, cursed in ipairs({ false, casters > 0 }) do
            local per = raw(row.mob, cursed) / top
            if per > 0 then
                table.insert(levels, math.ceil((row.mob.hp or 0) * (row.mob.ratio or 1) / per))
            end
        end
    end
    local score = -math.huge
    for _, level in ipairs(levels) do
        if level >= hp and level <= top and (level == hp or net > 0) then
            local heal       = level > hp and (level - hp) / net or 0
            local _, reached = line(level, casters > 0)
            local found      = reached * kept(heal) - heal - exposed(level)
            if found > score or (found == score and level < aim) then
                aim, score = level, found
            end
        end
    end
    local taken, most    = line(aim, false)
    local caught, coming = {}, {}
    local drawing        = {}
    local saved          = 0
    local wait           = 0
    for index = 1, taken do
        local row = rows[index]
        wait      = math.max(wait, row.at)
        saved     = saved + (row.at <= 0 and strikes(row.mob) or 0)
        table.insert(row.at <= 0 and caught or coming, row.mob.oid)
        if row.drawn then
            drawing[tostring(row.mob.oid)] = true
        end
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
    if curse ~= nil and (losing or added_by * kept(laying / 1000) - most * (1 - kept(laying / 1000)) - laying / 1000 <= 0) then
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
    -- The walk for more is for one no mob comes for: a pack walked with shuts me in, so with one on me I draw and wait
    -- for what I see and cast where I am (user 11-30: barred while gathering, I cast or wait there; user 12-01:
    -- gathering is what shuts me in). Walked for while its ground held the pack, a 검성 led 10 to 12 흉노 about
    -- 흉노족5 for 53s, then 23 of them to its south wall, was shut in there and fell, and its two 진선 after it
    -- (online 20261201-153838, 38-145s): its ground is counted once for each crewmate that sees a tile, so it holds a
    -- pack on paper long after it would on the floor.
    if (most + found * each) * kept(roam) - roam > most and need == 0 then
        -- There is a walk to take only while the floor has a place I have not looked at (floor.spawn_area): asked by
        -- the mobs it should hold alone, the walk would go on for those ended or gone elsewhere.
        local step = require("brain.tasks.floor").spawn_area(snap, query)
        if step ~= nil and step.kind == ACTION.MOVE then
            search = { count = found, time = roam * 1000 }
        end
    end
    -- What the pack holds is told by the mobs of it the cast ends at that hp, each as my crew can curse it, and what is
    -- in the reach now by the mobs it ends as they stand. Beside me, the cast frees me where it ends every mob there.
    local pack  = 0
    local now   = 0
    local freed = nil
    for index, row in ipairs(rows) do
        if index <= taken and lethal(row.mob, casters > 0) then
            pack = pack + 1
        end
        if row.at <= 0 and lethal(row.mob, false, true) then
            now = now + 1
        end
        if math.abs(row.mob.x - snap.world.x) + math.abs(row.mob.y - snap.world.y) == 1 and combat.hits(row.mob) then
            freed = freed ~= false and lethal(row.mob, false, true)
        end
    end
    -- The cast is paid for with the hp it spends, back at the rate it is healed, and with the mana of it and of my
    -- buffs laid with it, at what a point of mana makes on this floor: a plan is made only where the cast is worth
    -- more than that (user 12-01: no fixed count of mobs).
    local mana = cast.mp
    for _, name in ipairs(added) do
        local buff = magic.spells[name]
        mana       = mana + ((buff or {}).role == "BUFF" and amount(buff.mp, snap.self) or 0)
    end
    local spent = amount(cast.spell.hp_spend, { hp = aim, mp = snap.self.mp or 0, max_mp = snap.self.max_mp or 0 })
    local cost  = (regen > 0 and spent / regen or math.huge) + (rate > 0 and value.spend(snap, query) * mana / rate or 0) + exposed(aim)
    return {
        lethal     = pack,
        lethal_now = now,
        freed      = freed == true,
        aim        = aim,
        drawing    = drawing,
        gathered   = #coming == 0,
        cost       = cost,
        spell      = cast.name,
        slot       = cast.slot,
        mp         = cast.mp,
        caught     = caught,
        coming     = coming,
        more       = #coming,
        search     = search,
        buffs      = added,
        curse      = curse,
        owed       = curse ~= nil and owed or 0,
        laying     = curse ~= nil and math.ceil(owed / casters) * window or 0,
        saved      = saved,
        later      = (search ~= nil and (most + found * each) * kept(roam) - roam or most) + (curse ~= nil and added_by * kept(laying / 1000) - laying / 1000 or 0),
        usual      = math.min(total, density * shift * (2 * data.sight.y + 1)) / kills,
        whole      = total / kills,
        wait       = wait,
    }
end

-- The plan of the one that fronts its crew on a floor it hunts, with its crew about it, from the moment it steps on
-- the floor (user 12-01: the plan is made at once), wherever the cast is worth more than it costs. Its stage is what
-- is still to come before the cast: the mobs worth their wait drawn and come (gather), my crew's curses on them
-- (curse), the aura it is cast in (join), then the cast itself, made once my hp is at the hp it is worth waiting for
-- (user 12-01: under 진백호령 and 파력무참, every mob cursed; the share of the bar and the count of mobs are the
-- plan's own, by their worth). The curses and the aura are waited for no longer than the ones still owed take from
-- when the pack was last gathered or a curse last landed or fell due, and a plan that is not ready by then is dropped
-- for the floor: timed from when the pack was first gathered, a 검성 cast at eleven 흉노 with the one that walked in
-- last uncursed (online 20261201-100126, 42.0s).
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
    local off = snap.record.memory.sweep_off == snap.world.map
    if here and off == false and require("brain.trees.hunt").done(snap, query) then
        here = false
    end
    if snap.self.ghost == false and snap.world.x ~= nil and here and off == false and snap.record.memory.rising ~= true and (#(snap.party or {}) == 0 or party.fronts(snap, query)) then
        local begun = snap.record.memory.sweeping
        for _, cast in ipairs(listed(snap, query)) do
            if begun == nil or begun == cast.name then
                local found = weigh(snap, query, cast)
                if found ~= nil and found.later > found.cost and (best == nil or found.later - found.cost > best.later - best.cost) then
                    best = found
                end
            end
        end
        -- A plan begins ready: at the hp it is cast at, so the fight goes on as ever until then (user 12-01: ready
        -- before it draws a mob). Begun at 23% of its bar in the middle of a fight, a 검성 held its 백호참 for the
        -- cast and swung for 29s with up to 15 흉노 about it until the plan lapsed, then struck from 98% with them
        -- all on it and fell 19s on (online 20261201-133714, 13:40:47-13:41:35).
        if best ~= nil and begun == nil and (snap.self.hp or 0) < best.aim then
            best = nil
        end
    end
    if best ~= nil then
        local now    = snap.now or 0
        local window = combat.cast(snap)
        local since  = snap.record.memory.sweep
        local waited = since ~= nil and now - since or 0
        local on     = {}
        for _, name in ipairs(snap.buffs or {}) do
            on[name] = true
        end
        -- The aura is told by the crewmate that lays it, on me or not: told by the buffs still to come, it went from
        -- the plan once it was on, and a 검성 cast 포효검황 with no crewmate to keep it on (online 20261201-102123).
        local member, spell = lays(snap)
        local aura          = spell ~= nil and spell.aura or nil
        best.aura           = aura
        best.poet           = member ~= nil and { name = member.self.name, x = member.world.x, y = member.world.y, radius = spell.radius or 0 } or nil
        local steps         = best.poet ~= nil and
        math.max(0, math.abs(best.poet.x - snap.world.x) - best.poet.radius) + math.max(0, math.abs(best.poet.y - snap.world.y) - best.poet.radius) or 0
        local slow          = 0
        for _, mob in ipairs(snap.world.mobs or {}) do
            if mob.x ~= nil and combat.hits(mob) then
                slow = math.max(slow, mob.speed or 0)
            end
        end
        local bound = best.laying + steps * (snap.pace.step or data.walk) + 2 * window
        -- The stages go one way: once the pack is gathered, a mob that comes after is not waited for. Judged anew at
        -- each look, the line of mobs worth their wait came and went with the kite's room as they walked, and a 검성
        -- went from gathering to cursing and back four times in six seconds (offline floor-entry scene, profile
        -- w4pp, plan-only run, lane 3, 0-6.1s).
        if since == nil and (best.gathered == false or best.search ~= nil) then
            best.stage = "gather"
        elseif best.curse ~= nil and waited <= best.laying + 2 * window then
            best.stage = "curse"
        elseif aura ~= nil and on[aura] == nil and best.poet ~= nil and waited <= bound then
            best.stage = "join"
        else
            best.stage = "cast"
        end
        -- The aura is laid anew only once it has lapsed (spell 4018: none is laid on one that holds it), so the cast is
        -- made while what is left of it outlasts the cast's way to the server, and waits out the lapse otherwise: cast
        -- with 565ms of it left, a 검성's 포효검황 ended five of eight 흉노, and with 1.6s or more every one of them
        -- (online 20261201-132800 and 102308).
        local holds = aura == nil or best.poet == nil or (on[aura] ~= nil and ((snap.buff_left or {})[aura] or 0) > combat.cooldown(snap) +
            math.max((snap.pace or {}).turn or 0, (snap.pace or {}).latency or 0))
        best.ready  = best.stage == "cast" and holds and (snap.self.hp or 0) >= best.aim
        best.lapsed = best.stage == "cast" and best.ready == false and waited > bound + slow * (data.sight.x + data.sight.y)
        best.worth  = best.later * value.baseline(snap, query).value
        best.at     = now
        best.spot   = { map = snap.world.map, x = snap.world.x, y = snap.world.y }
    end
    plans[snap] = best or false
    return best
end

-- Whether a buff that raises an area cast is kept for it: the one that casts it makes its plan with every such buff
-- ready (raised), so a buff laid in the fight as the cast comes back leaves the cast without a plan for the buff's
-- delay. It is kept while the cast comes back before the buff would, ready or not, for one that can make the plan:
-- one whose bar holds the cast and its own buffs, on a floor its crew hunts that it has not given the plan up on. Laid by their 진선 in
-- the fight, 파력무참 was cooling as 포효검황 came back, and a 검성 cast it at 10s and next at 298s of six minutes
-- (offline floor-entry scene, profile w4pp, full fight, lane 1); kept forever, it would be lost to a crew whose
-- caster cannot plan.
function M.keeps(snap, query, caster, delay)
    if M.on == false or caster == nil or caster.ghost or caster.off == caster.map then
        return false
    end
    local hunted = false
    for _, floor in ipairs((party.plan(snap, query) or {}).floors or {}) do
        hunted = hunted or floor.map == caster.map
    end
    if hunted == false then
        return false
    end
    local own = 0
    for _, learned in ipairs(caster.spells or {}) do
        local buff = magic.spells[learned.name]
        if buff ~= nil and buff.role == "BUFF" and buff.self == true and buff.aura == nil and ((buff.boost or {}).skill_damage_rate or 0) > 0 then
            own = own + amount(buff.mp, caster)
        end
    end
    for _, learned in ipairs(caster.spells or {}) do
        local cast = magic.spells[learned.name]
        if cast ~= nil and cast.role == "AREA" and cast.hp_spend ~= nil and type(cast.delay) == "number" and cast.delay > 0 and (caster.max_mp or 0) >= amount(cast.mp, caster) + own and
            ((caster.left or {})[learned.name] or 0) < delay * 1000 then
            return true
        end
    end
    return false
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
