local data     = require("brain.data.combat")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local escort   = require("brain.policies.escort")
local ground   = require("brain.policies.ground")
local party    = require("brain.policies.party")
local tree     = require("brain.tree")
local aid      = require("brain.tasks.aid")
local field    = require("brain.tasks.field")
local muster   = require("brain.tasks.muster")
local rest     = require("brain.tasks.rest")
local recovery = require("brain.policies.recovery")
local thirst   = require("brain.policies.thirst")
local restore  = require("brain.trees.restore")
local together = require("brain.trees.together")

local choose, when, act = tree.select, tree.when, tree.act

local function position(snap, floors)
    for index, floor in ipairs(floors) do
        if floor.map == snap.world.map then
            return index
        end
    end
    return nil
end

local function occupy(snap, plan)
    local floor = plan.floors[position(snap, plan.floors)]
    return {
        map = floor.map,
        rate = floor.kills,
        load = (floor.kills or 0) / (#(snap.party or {}) + 1),
        exp = floor.rate,
        deaths = floor.deaths,
        margin = floor.margin,
        wear = floor.wear,
        extra = floor.crowd,
        name = plan.name,
        crew = #(snap.party or {})
    }
end

local function claimed(propose)
    return function(snap, facts)
        local action = propose(snap, facts)
        if action ~= nil then
            local plan  = party.plan(snap, facts)
            local floor = plan.floors[1]
            if floor.kills ~= nil then
                action.occupy = {
                    map = floor.map,
                    rate = floor.kills,
                    load = floor.kills / (#(snap.party or {}) + 1),
                    name =
                        plan.name
                }
            end
        end
        return action
    end
end

local function occupied(propose)
    return function(snap, facts)
        local action = propose(snap, facts)
        if action ~= nil then
            action.occupy = occupy(snap, party.plan(snap, facts))
        end
        return action
    end
end

local function leg()
    return math.min(data.sight.x, data.sight.y) - data.adjacent
end

local function stride(snap, x, y, range)
    return math.max(range, math.abs(x - snap.world.x) + math.abs(y - snap.world.y) - leg())
end

-- From floor to floor of a ground the crew goes on as it comes in from outside, all together and ready (muster; user
-- 11-25). Waited for by where its healers stood alone, a striker left behind following on its own, a 검성 crossed at
-- 54% of its hp with its two 진선 at 0% and 2% of their mana and died on the floor it came onto (online
-- 20261124-194600, 19:50:07-14). Waiting for one and all at each exit once cost a 검황 among five 진선 27% of its time
-- on the floor (online 20261120-205544).
local function gathered(snap, facts, maps, spot, hunting)
    return party.gathered(snap, facts, party.members(snap), maps, spot, hunting) and
        (hunting ~= true or muster.ready(snap, facts))
end

-- The vanguard does not judge the crew ready to go in: the leader does, and orders the crossing by moving the rally
-- inside onto the vanguard (party.entry).
local function ordered(snap, _facts, maps)
    local rally = (party.leader(snap) or {}).rally
    return rally ~= nil and rally.name == snap.self.name and rally.map == maps[1]
end

-- A hunting walk goes a leg along its way and looks again, the leg counted in steps toward a goal that stays put.
-- Counted as a straight line nearer the goal, the goal changed with every look: a rogue walked five steps east round
-- a wall to its exit and five back west for 480s (offline RO+PO 흉가 seed 1, 180-660s, run 17:35), and a warrior
-- walked up beside a wall, nearest its exit in a straight line, and stood there for 700s (WA+PO 흉가 seed 2).
local function stage(snap, facts, maps, hunting, ready)
    local route = facts.route(maps)
    local exit  = route ~= nil and route.path ~= nil and route.path[1] or nil
    if exit == nil or exit.x == nil then
        return { kind = ACTION.MOVE, dest = { maps = maps } }
    end
    -- The exit is reached in walking steps, as the rally is, and a crewmate is gathered there by its walk to me
    -- (below, and together.cross_after): four tiles off in a straight line, the stairs of 흉가 93 are 26
    -- steps round a wall from the passage west of them, and a warrior that counted itself there set its crew
    -- crossing from the passage. Each took its own way through the one-tile necks, a skeleton in a neck sent whoever
    -- looked then round the floor the other way, and the three were apart 11-32s seven times (offline profile trio
    -- seeds 3, 4 and 7 and profile trio rooted seed 3, run 22:02).
    -- The walk toward it goes the same way and stops as many steps short, not on reaching a tile beside it: let end
    -- beside it, a mage one tile north of the door of 천상계제이계 at 632 (11,29), which is entered from the other
    -- side, counted itself far, walked, was already there, and did so 14,000 times in ten minutes (online 184023), and
    -- its crewmate following it did the same at the tile west of it (follow_entry, online 192020).
    local far = together.walk(snap, facts, snap, exit)
    if far > data.adjacent then
        return {
            kind = ACTION.MOVE,
            dest = {
                map = snap.world.map,
                x = exit.x,
                y = exit.y,
                range = 0,
                steps = math.min(hunting and leg() or far, far - data.adjacent)
            }
        }
    end
    local spot = hunting == true and snap.world or exit
    -- The wait there for the crew is told (gathering), so a crewmate farther off than gathered counts walks to where
    -- I wait, as each member walks to the entrance coming in from outside (follow_entry): told to no one, a 도적 nine
    -- steps from its 전사 at the way off 사마귀굴 414 waited for the 전사 to walk on while the 전사 waited for it within
    -- eight, and the three stood 183s (offline profile trio seed 19, 297-480s, run 20261126-021227). It is its own
    -- word, not the leash's: the leash also keeps a crewmate under blows from stepping off them (together step_off),
    -- which a wait at the way on does not ask for.
    if ready(snap, facts, maps, { map = snap.world.map, x = spot.x, y = spot.y }, hunting) == false then
        return (hunting == true and together.to_rally(snap, facts)) or together.waiting(snap, facts, exit) or
            { kind = ACTION.HOLD, gathering = hunting == true or nil }
    end
    return { kind = ACTION.MOVE, dest = { maps = maps } }
end

local function leader(snap)
    return snap.leader == snap.self.name
end

local function vanguard(snap, facts)
    return party.vanguard_name(snap, facts) == snap.self.name
end

local function not_vanguard(snap, facts)
    return vanguard(snap, facts) == false
end

-- The vanguard leads the group in from the entrance whoever leads the group, the leader without one named (user 11-14:
-- the vanguard always goes in first).
local function leads_entry(snap, facts)
    local name = party.vanguard_name(snap, facts)
    return name == snap.self.name or (name == nil and leader(snap))
end

-- Entering from outside always works the same way: the group decided the ground, every member walks to
-- its entrance on its own (after its own servicing, or after a flight), and they go in together from
-- there. Walking with crew or fetching by a rally pulled the leader back to wherever a member was, and
-- after a flight let the fleer walk back in alone.
local function lead_gate(snap, facts)
    local plan = party.plan(snap, facts)
    local gate = party.entry_gate(snap, facts, plan)
    if snap.world.map ~= gate then
        return { kind = ACTION.MOVE, dest = { maps = { gate } } }
    end
    return stage(snap, facts, { plan.floors[1].map }, nil, leader(snap) and gathered or ordered)
end

local function doorway(facts, floor, map, from)
    local route = from ~= nil and facts.path({ maps = { floor } }, nil, nil, from) or facts.route({ floor })
    local found = nil
    for _, hop in ipairs(route ~= nil and route.path or {}) do
        if hop.dest == floor and hop.map == map then
            found = hop
        end
    end
    return found
end

local entry_waits = {}

-- A vanguard that set off into the ground from the door is over once it is gone from my sight: its profile shows it at
-- the door until it decides inside, and waited for till then, a mage stood at the door of 졸본흑해골굴 while its
-- vanguard, struck on landing with no crew beside it, walked back out to it, four times in four minutes (online 060721,
-- 06:09-06:13).
local function crossed(snap, facts, lead, door)
    local world = lead.world
    if facts.ally == nil or world.map ~= snap.world.map or world.x == nil or lead.heading == nil then
        return false
    end
    local inward = false
    for _, map in ipairs(lead.heading) do
        inward = inward or ground.floor_at(map) ~= nil
    end
    return inward and math.abs(world.x - door.x) + math.abs(world.y - door.y) <= data.adjacent and
        facts.ally(lead.self.name) == nil
end

local function wait_entry(snap, lead, branch)
    local leader = party.leader(snap) or {}
    local function placed(entry)
        return type(entry) == "table" and
            string.format("%s@%s:%s,%s", tostring(entry.name or entry.by), tostring(entry.map), tostring(entry.x),
                tostring(entry.y)) or "-"
    end
    local servicing = type(leader.servicing) == "table" and
        string.format("%s/%s", tostring(leader.servicing.at), tostring(leader.servicing.leave)) or "-"
    local rescue    = type(leader.rescue) == "table" and
        string.format("%s<-%s", tostring(leader.rescue.name), tostring(leader.rescue.by)) or "-"
    local reason    = string.format(
        "%s lead=%s@%s heading=%s leader=%s heading=%s servicing=%s joined=%s rescue=%s rally=%s regrouping=%s",
        branch, tostring(lead ~= nil and lead.self.name or nil), tostring(lead ~= nil and lead.world.map or nil),
        table.concat(lead ~= nil and lead.heading or {}, ","), tostring((leader.self or {}).name),
        table.concat(leader.heading or {}, ","), servicing, tostring(leader.joined), rescue, placed(leader.rally),
        tostring(party.regrouping(snap)))
    if entry_waits[snap.self.name] ~= reason then
        entry_waits[snap.self.name] = reason
        log("debug", string.format("[brain:entry] bot=%s at %s:%s,%s waits %s lead_at=%s,%s", snap.self.name,
            tostring(snap.world.map), tostring(snap.world.x), tostring(snap.world.y), reason,
            tostring(lead ~= nil and lead.world.x or nil), tostring(lead ~= nil and lead.world.y or nil)))
    end
    return { kind = ACTION.HOLD }
end

local function follow_entry(snap, facts)
    local plan = party.plan(snap, facts)
    local lead = party.vanguard(snap, facts) or party.leader(snap)
    local gate = plan.gate or plan.floors[1].map
    if lead == nil or lead.world.x == nil then
        return wait_entry(snap, lead, "no_lead")
    end
    -- While the leader is outside the ground a member never goes in on its own: it walks to the entrance of
    -- the gate map, waits there, and follows only when the leader crosses from that gate. Following the
    -- leader around made the fleer re-enter alone and flee again and again (trio rooted, 777-870s), and
    -- walking to wherever the leader stood on the gate map sent a warrior already at the entrance across
    -- 국내성 after a leader that had just left it (online group, 14:44:55); the leader waits at the same
    -- entrance (stage), so both meet there whatever either did on the way. With the leader already inside,
    -- the member goes to the leader, except right after a flight: the leader inside is about to leave too
    -- (party.regrouping).
    -- The member crosses once the one it follows, the vanguard, is over: crossing in the decision it set off in, the
    -- crew landed with it in any order (online trio 085344).
    local regate = party.entry_gate(snap, facts, plan)
    if ground.floor_at(lead.world.map) == nil or party.regrouping(snap) or party.outbound(snap, regate) then
        if snap.world.map ~= regate then
            return { kind = ACTION.MOVE, dest = { maps = { regate } } }
        end
        local from = lead.world.map == regate and
            { map = lead.world.map, x = lead.world.x, y = lead.world.y, level = lead.self.level } or nil
        local door = doorway(facts, plan.floors[1].map, regate, from)
        -- Gone from sight, the vanguard is over, and the crew goes in on what it posts from the landing (party.crossable,
        -- below) rather than on the profile it left at the door.
        if door ~= nil and crossed(snap, facts, lead, door) then
            return wait_entry(snap, lead, "crossed")
        end
        if door == nil then
            if lead.world.map ~= regate or
                math.abs(lead.world.x - snap.world.x) + math.abs(lead.world.y - snap.world.y) <= data.adjacent then
                return wait_entry(snap, lead, "outside_no_door")
            end
            return { kind = ACTION.MOVE, dest = { map = regate, x = lead.world.x, y = lead.world.y, range = data.adjacent } }
        end
        -- The entrance is reached in walking steps, as the leader reaches it (stage): four tiles south of the
        -- entrance and 62 steps round a wall from it, a poet waited there for a warrior that waited four steps
        -- north of the entrance for the poet, each for good (offline WA+PO 세작 seed 0 from 729s and WA+PO 흉가
        -- seed 2 from 754s, run 22:46). It is waited at off the way (together.waiting).
        local spot = together.waiting(snap, facts, door)
        if spot ~= nil then
            return spot
        end
        local far = together.walk(snap, facts, snap, door)
        if far <= data.adjacent then
            return wait_entry(snap, lead, ground.floor_at(lead.world.map) == nil and "outside_at_door" or
                party.regrouping(snap) and "regrouping_at_door" or "outbound_at_door")
        end
        return {
            kind = ACTION.MOVE,
            dest = { map = regate, x = door.x, y = door.y, range = 0, steps = far - data.adjacent }
        }
    else
        local first = plan.floors[1].map
        local door  = snap.world.map == regate and lead.world.map == first and doorway(facts, first, regate, nil) or nil
        if door ~= nil and party.crossable(snap, facts, lead, { map = first, x = door.ax, y = door.ay }) == false then
            local spot = together.waiting(snap, facts, door)
            if spot ~= nil then
                return spot
            end
            local far = together.walk(snap, facts, snap, door)
            if far > data.adjacent then
                return {
                    kind = ACTION.MOVE,
                    dest = { map = regate, x = door.x, y = door.y, range = 0, steps = far - data.adjacent }
                }
            end
            return wait_entry(snap, lead, "landing")
        end
        -- While the group is scattered the member goes where the leader's rally point says, not to wherever
        -- the leader happens to be: walking to the leader crossed the leader coming to fetch it.
        local rallied = together.to_rally(snap, facts)
        if rallied ~= nil and rallied.kind == ACTION.HOLD then
            return wait_entry(snap, lead, "rally:" .. tostring(rallied.why))
        elseif rallied ~= nil then
            return rallied
        end
    end
    if lead.world.map ~= snap.world.map and lead.heading == nil then
        local reachable = facts.route({ lead.world.map }) ~= nil
        return { kind = ACTION.MOVE, dest = { maps = { reachable and lead.world.map or plan.floors[1].map } } }
    end
    local arrived = lead.heading == nil
    for _, map in ipairs(lead.heading or {}) do
        arrived = arrived or map == snap.world.map
    end
    if arrived == false then
        return { kind = ACTION.MOVE, dest = { maps = lead.heading } }
    end
    if lead.world.map ~= snap.world.map then
        return wait_entry(snap, lead, "heading_here")
    end
    -- Follow to where the leader is going, not to where it stood: on a large map a walk to the leader's
    -- old tile took over a minute and ended far from the exit the leader was waiting at.
    local going = lead.going ~= nil and lead.going.map == snap.world.map and lead.going or lead.world
    if math.abs(going.x - snap.world.x) + math.abs(going.y - snap.world.y) <= data.adjacent then
        return wait_entry(snap, lead, "beside_lead")
    end
    return { kind = ACTION.MOVE, dest = { map = snap.world.map, x = going.x, y = going.y, range = data.adjacent } }
end

local function solo_entry(snap, facts)
    local plan = party.plan(snap, facts)
    local leg  = snap.record.memory.leg
    local aim  = plan.floors[1].map
    for _, entry in ipairs(leg ~= nil and leg.name == plan.name and plan.floors or {}) do
        if entry.map == leg.map then
            aim = leg.map
        end
    end
    return { kind = ACTION.MOVE, dest = { maps = { aim } }, aim = plan.name }
end

local function short_of_mana(snap, facts)
    return rest.outside(snap, facts) and (snap.self.mp or 0) < rest.mana_need(snap, facts)
end

-- The bar is topped up with a 공력증강 only where its mana comes cheaper than a drink of it and than what a point of
-- mana is worth (value.spend). Cast whenever the bar was short, a 현인 at 87% and then 85% of its bar charged twice by
-- the town, down to 1.5% of its hp, and healed itself for four minutes while its partner waited (online
-- 20261120-214242, 21:43:28-21:48:35).
local function tops_up(snap, facts)
    local value = require("brain.policies.value")
    local each  = thirst.price(snap, facts)
    return each < value.spend(snap, facts, nil) and
        (#recovery.doses(snap, "mp") == 0 or each < value.refill(snap, facts, value.baseline(snap, facts)))
end

local function charge_up(snap)
    return { kind = ACTION.CAST, slot = recovery.spells(snap).charge.slot }
end

local function drink_up(snap, facts)
    local doses = recovery.doses(snap, "mp")
    return #doses > 0 and
        { kind = ACTION.USE, item = rest.dose(doses, rest.mana_need(snap, facts) - (snap.self.mp or 0)) } or nil
end

-- On a floor the bar is charged back while no blow after the charge could end me (recovery.exposed), whenever its mana
-- comes cheaper than what a point of it is worth, spent on a strike or on the heals it turns into a crewmate's (as a
-- cure weighs it, restore), before I walk on with the crew: the walk waits a cast, and the crew
-- waits for a healer resting (party.gathered). Left to the empty bar's charge after the hunt (restore.recuperate), three
-- 진선 at 1-2% of their bars walked 18s behind their 검황 to the next floor with no mob about, came onto fourteen 흉노
-- where a charge would have ended them, and two died (online 20261121-021747, 02:26:14-02:26:48; user 11-21: a 공력증강
-- can be cast at any time).
local function recharge(snap, facts)
    local value = require("brain.policies.value")
    local mana  = math.max(value.spend(snap, facts, nil), value.held(snap, facts, nil))
    if recovery.exposed(snap, facts) or thirst.price(snap, facts) >= mana then
        return nil
    end
    return { kind = ACTION.CAST, slot = recovery.spells(snap).charge.slot }
end

local function recharges(snap, facts)
    return recharge(snap, facts) ~= nil
end

-- One that leads the hunt goes on along its leg while it crosses the ground between two floors (party.crossing), as the
-- walk it set off on from the floor's exit went (next_floor): the entrance is where a group gathers coming in from
-- outside (lead_gate), and a crewmate crossing with it follows it to where it heads (follow_entry). Staged at the exit
-- for the crew to gather as on a floor, the leader waited on 애팬시아 for its mage, which waited beside it in turn, for
-- nine minutes (online 20261118-190122).
local function cross_on(snap, facts)
    local leg = snap.record.memory.leg
    return { kind = ACTION.MOVE, dest = { maps = { leg.map } }, leg = leg }
end

local enter = choose({
    when(short_of_mana, choose({
        when(tops_up, restore.guarded(act("REST", charge_up, "top_up"))),
        act("REST", drink_up, "top_up"),
    })),
    when(function(snap)
        return together.grouped(snap) == false
    end, act("FIELD", claimed(solo_entry), "solo_entry")),
    when(leads_entry, choose({
        when(party.crossing, act("FIELD", claimed(cross_on), "cross_on")),
        act("FIELD", claimed(lead_gate), "lead_gate"),
    })),
    act("FIELD", claimed(follow_entry), "follow_entry"),
}, "enter_ground")

-- A prey I must walk round a wall for is walked to the whole way round, not to the tiles nearest it in a straight
-- line: those stood by the wall, the swing found no way and the next walk went round anyway (offline profile pair
-- rooted striker seed 1, 34-45s, run 13:15).
local function close_on(snap, found)
    local range = stride(snap, found.mob.x, found.mob.y, 1)
    local round = found.steps ~= nil and found.distance ~= nil and found.steps > found.distance - 1
    if found.choice.approach and found.via == nil and (round or range > 1) then
        return {
            kind = ACTION.MOVE,
            dest = { map = snap.world.map, x = found.mob.x, y = found.mob.y, range = round and 1 or range, mob = found.mob.oid }
        }
    end
    return battle.propose(found)
end

-- The crewmate the leader sent me to save comes before my own prey: the mob in my way to it first, then the
-- ones on it (party.rescue_share), and with none in sight I walk to it. The strike is priced like any other
-- (aid.net); one its mana does not pay for leaves the crewmate to my heals and the crew.
local function rescue(snap, facts)
    local victim = together.on_ground(snap, facts) and party.rescued(snap, facts) or nil
    if victim == nil or victim.world.map ~= snap.world.map or victim.world.x == nil or
        math.abs(victim.world.x - snap.world.x) + math.abs(victim.world.y - snap.world.y) <= 1 then
        return nil
    end
    local found = battle.target(snap, facts, function(mob)
        return party.rescue_share(snap, facts, mob) > 0 and field.castable(snap, facts, mob)
    end)
    if found == nil then
        return { kind = ACTION.MOVE, dest = { map = victim.world.map, x = victim.world.x, y = victim.world.y, range = 1 } }
    elseif aid.net(snap, facts, found) < 0 then
        return nil
    end
    return close_on(snap, found)
end

-- A crewmate walled in is freed by striking the mobs on it: nobody struck the foxes round a poet on 흉가 91
-- that were no prey of the floor, and the group waited for good (offline RO+PO 흉가 seed 2, 300s). The strike
-- is worth what any strike is (below): freeing its warrior, a poet cast 화염주 that a heal was worth more than
-- (online team, 20:26 and 21:00).
local function free_member(snap, facts)
    for _, member in ipairs(party.members(snap)) do
        local world = member.world
        if (member.pinned or member.walled) and member.self.ghost == false and world.map == snap.world.map and
            world.x ~= nil then
            local found = battle.target(snap, facts, function(mob)
                return math.abs(mob.x - world.x) + math.abs(mob.y - world.y) <= 1 and combat.hits(mob) and
                    field.castable(snap, facts, mob)
            end)
            if found ~= nil and aid.net(snap, facts, found) >= 0 then
                return battle.propose(found)
            end
        end
    end
    return nil
end

local function strike(snap, facts)
    local plan  = party.plan(snap, facts)
    local found = field.target(snap, facts, plan.floors[position(snap, plan.floors)].targets)
    if found == nil then
        return nil
    end
    -- Beside a crewmate that turns hp into damage, a strike is worth its share of the kill less what its mana
    -- would heal that crewmate, and below that I keep with the crew instead of swinging. Counted free, as a
    -- spell is beside a plain swing, a poet cast 화염주 at full mana and then had to charge for the warrior's
    -- heal (online group, 16:23, 14 of 66 화염주). A vanguard that holds back still has prey here for its crew,
    -- so it stays instead of moving on: falling through to the next floor, the one in front left its warrior
    -- fighting on 국내해골굴1 (online group, 16:47).
    if aid.net(snap, facts, found) < 0 then
        return vanguard(snap, facts) and { kind = ACTION.HOLD } or nil
    else
        return close_on(snap, found)
    end
end

local function several(snap, facts)
    return #party.plan(snap, facts).floors > 1
end

local function left_floors(snap, leg)
    local left = {}
    for map, at in pairs(leg ~= nil and leg.left or {}) do
        left[map] = at
    end
    left[snap.world.map] = snap.now
    return left
end

local function regrown(snap, floor)
    local leg = snap.record.memory.leg
    return leg == nil or leg.left == nil or leg.left[floor.map] == nil
end

local function other_floor_ready(snap, facts)
    local plan = party.plan(snap, facts)
    for _, floor in ipairs(plan.floors) do
        if floor.map ~= snap.world.map and regrown(snap, floor) then
            return true
        end
    end
    return false
end

local function next_floor(snap, facts)
    local plan = party.plan(snap, facts)
    local nxt  = plan.floors[position(snap, plan.floors) % #plan.floors + 1]
    local leg  = snap.record.memory.leg
    for offset = 1, #plan.floors do
        local floor = plan.floors[(position(snap, plan.floors) + offset - 1) % #plan.floors + 1]
        if floor.map ~= snap.world.map and regrown(snap, floor) then
            nxt = floor
            break
        end
    end
    if leg ~= nil and leg.name == plan.name and leg.map ~= snap.world.map then
        for _, entry in ipairs(plan.floors) do
            if entry.map == leg.map then
                nxt = entry
            end
        end
    end
    local action = stage(snap, facts, { nxt.map }, true, gathered)
    action.leg = { name = plan.name, map = nxt.map, left = left_floors(snap, leg) }
    return action
end

local function nearest(snap, list)
    local range = math.min(data.sight.x, data.sight.y)
    local found = nil
    local best  = nil
    for _, entry in ipairs(list) do
        local cost = math.abs(entry.x - snap.world.x) + math.abs(entry.y - snap.world.y)
        if cost > range and (best == nil or cost < best) then
            found = entry
            best  = cost
        end
    end
    return found
end

local function roam_to(snap, spot)
    return {
        kind = ACTION.MOVE,
        dest = {
            map = snap.world.map,
            x = spot.x,
            y = spot.y,
            range = math.min(data.sight.x, data.sight.y),
            steps = leg()
        },
    }
end

local function waypoints(snap, facts)
    local plan   = party.plan(snap, facts)
    local width  = 2 * data.sight.x + 1
    local height = 2 * data.sight.y + 1
    local found  = {}
    local known  = {}
    for _, area in ipairs(facts.spawns(snap.world.map, plan.floors[position(snap, plan.floors)].targets) or {}) do
        for y = area.top + data.sight.y, area.bottom + data.sight.y, height do
            for x = area.left + data.sight.x, area.right + data.sight.x, width do
                local spot = { x = math.min(x, area.right), y = math.min(y, area.bottom) }
                spot.key   = spot.x .. "," .. spot.y
                if known[spot.key] == nil then
                    known[spot.key] = true
                    table.insert(found, spot)
                end
            end
        end
    end
    return found
end

local function unseen(snap, facts)
    local roam  = snap.record.memory.roam
    local keys  = roam ~= nil and roam.map == snap.world.map and roam.keys or {}
    local list  = {}
    local goals = {}
    for _, spot in ipairs(waypoints(snap, facts)) do
        if keys[spot.key] == nil then
            table.insert(list, spot)
            table.insert(goals, { x = spot.x, y = spot.y, range = math.min(data.sight.x, data.sight.y) })
        end
    end
    local paths = #goals > 0 and facts.steps ~= nil and facts.steps(snap.world.map, snap.world.x, snap.world.y, goals) or
        {}
    local open  = {}
    for index, spot in ipairs(list) do
        if paths[index] ~= false then
            table.insert(open, spot)
        end
    end
    return open
end

local function spawn_area(snap, facts)
    local list    = unseen(snap, facts)
    local viewed  = {}
    local best    = nil
    local closest = nil
    for _, spot in ipairs(list) do
        local dx = math.abs(spot.x - snap.world.x)
        local dy = math.abs(spot.y - snap.world.y)
        if dx <= data.sight.x and dy <= data.sight.y then
            table.insert(viewed, spot.key)
        elseif closest == nil or dx + dy < closest then
            best    = spot
            closest = dx + dy
        end
    end
    if best == nil then
        return #viewed > 0 and { kind = ACTION.HOLD, viewed = viewed } or nil
    end
    local action  = roam_to(snap, best)
    action.viewed = viewed
    return action
end

local function searching(propose)
    return function(snap, facts)
        local action = propose(snap, facts)
        if action ~= nil then
            action.searching = true
        end
        return action
    end
end

-- How long the search of this floor has left: its mobs spread at its density, swept a sight wide at a walk, from when
-- the search began here (now if it begins with this decision).
local function sweep_left(snap, facts)
    local plan  = party.plan(snap, facts)
    local floor = plan.floors[position(snap, plan.floors)]
    if (floor.density or 0) <= 0 or (floor.mobs or 0) <= 0 then
        return nil
    end
    local search = snap.record.memory.search
    local from   = search ~= nil and search.map == snap.world.map and search.from or snap.now
    local swath  = 2 * data.sight.y + 1
    return from + floor.mobs / floor.density / swath * (snap.pace.step or data.walk) - snap.now
end

local function lap_finished(snap, facts)
    local search = snap.record.memory.search
    if search == nil or search.map ~= snap.world.map or other_floor_ready(snap, facts) then
        return false
    end
    local left = sweep_left(snap, facts)
    return left ~= nil and (#unseen(snap, facts) == 0 or left <= 0)
end

local function finish_lap(snap, facts)
    local plan = party.plan(snap, facts)
    local maps = {}
    for _, floor in ipairs(plan.floors) do
        table.insert(maps, floor.map)
    end
    return { kind = ACTION.HOLD, revisit = 1, lap_done = { name = plan.name, maps = maps } }
end

local function seen_prey(snap, facts)
    local plan   = party.plan(snap, facts)
    local wanted = {}
    for _, name in ipairs(plan.floors[position(snap, plan.floors)].targets) do
        wanted[name] = true
    end
    local list = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and wanted[mob.name] ~= nil then
            table.insert(list, mob)
        end
    end
    local spot = nearest(snap, list)
    return spot ~= nil and roam_to(snap, spot) or nil
end

-- A floor with nothing on it sends nothing to decide on, so the hold looks again when its search is over (lap_finished):
-- held without that, a mage on the empty last floor of 천상계제이계 decided again only as its buffs ran out, every three
-- minutes, and stood there for six (online 20261118-183846). A search already over waits for what comes, as before.
local function idle(snap, facts)
    local left = sweep_left(snap, facts)
    return { kind = ACTION.HOLD, revisit = left ~= nil and left > 0 and left or nil }
end

-- While the crew is apart I wait for it where it meets, and the mobs there are fought from where I wait: a crewmate
-- they hold is freed, a step off them is taken where the blows it spares are worth its walk (together.step_first),
-- and a blow that needs no walk is struck, a walk taking me off the meeting point. Waited for standing, five poets and
-- a rogue that had crossed into 흉노족5 ahead of their warrior stood among the 흉노 at the entrance for 37s, and the
-- warrior that came in last was walled in by them (online 20261122-141701, 14:18:57-14:19:43; user 11-22: waiting,
-- keep off the mobs or strike the one in front).
local freeing  = act("FIELD", occupied(free_member), "free_member")
local stepping = act("FIELD", together.step_first, "step_off")
local striking = act("FIELD", occupied(strike), "strike")

local function traced(node, snap, facts)
    local found, path = tree.run(node, snap, facts)
    if found ~= nil then
        found.via = table.concat(path, ">")
    end
    return found
end

local kept = tree.node("keep_together", function(snap, facts)
    local found = traced(together.keep, snap, facts)
    if found == nil or found.action == nil or found.action.kind ~= ACTION.HOLD then
        return found
    end
    local freed = traced(freeing, snap, facts) or traced(stepping, snap, facts)
    if freed ~= nil then
        return freed
    end
    local blow     = traced(striking, snap, facts)
    local action   = blow ~= nil and blow.action or nil
    local maneuver = action ~= nil and action.kind == ACTION.ATTACK and action.maneuver or nil
    return maneuver ~= nil and (maneuver.steps or 0) == 0 and blow or found
end)

local mustering = choose({
    when(muster.thirsts, choose({
        when(muster.dry, act("REST", muster.sip, "muster_sip")),
        restore.guarded(act("REST", charge_up, "muster_charge")),
    })),
    act("AID", muster.heal, "muster_heal"),
}, "muster")

local on_ground = choose({
    when(recharges, restore.guarded(act("REST", recharge, "recharge"))),
    act("FIELD", occupied(free_member), "free_member"),
    act("FIELD", occupied(strike), "strike"),
    mustering,
    when(several, choose({
        when(together.grouped, choose({
            when(not_vanguard, together.advance),
            when(party.stays, together.advance),
        })),
        when(other_floor_ready, act("FIELD", occupied(next_floor), "next_floor")),
    })),
    when(together.grouped, when(not_vanguard, together.follow)),
    when(lap_finished, act("FIELD", finish_lap, "lap_done")),
    act("FIELD", searching(occupied(spawn_area)), "spawn_area"),
    act("FIELD", searching(occupied(seen_prey)), "seen_prey"),
    act("FIELD", searching(idle), "no_prey"),
}, "on_ground")

-- Servicing is decided for the whole group (decide.lap): a member still on a hunting floor first walks
-- out to the entrance, then services on its own outside. Staying on the floor kept it hunting alone
-- while the others serviced (WA+PO 세작, 656s).
-- A crewmate still fighting on this floor is not left behind: the group leaves once its fight is over
-- (walking out first split the group on the floor, RO+PO and WA+PO, 610-660s).
local function servicing_on_floor(snap, facts)
    local servicing = snap.record.memory.servicing
    if together.grouped(snap) == false or servicing == nil or servicing.leave ~= true or
        ground.floor_at(snap.world.map) == nil or party.returned(snap, facts) then
        return false
    end
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and party.held(member) then
            return false
        end
    end
    return true
end

local function head_out(snap, facts)
    local plan = party.plan(snap, facts)
    if plan == nil then
        return nil
    end
    return { kind = ACTION.MOVE, dest = { maps = { party.entry_gate(snap, facts, plan) } } }
end

return choose({
    when(servicing_on_floor, act("FIELD", head_out, "service_exit")),
    -- A floor I am only passing through is left for the entrance as one is for servicing, as the crew gathers there:
    -- held on it as the group's meeting point, a warrior back from the shop behind 연청산소 stood on the floor it came
    -- out on, five floors in, and its poet left the entrance to walk them alone, 72s in every one of nine seeds
    -- (offline WA40+PO40 seeds 0-8, run 07:06).
    when(party.passing_through, act("FIELD", head_out, "to_entrance")),
    when(function(snap, facts)
        if field.wanted(snap, facts) then
            return true
        end
        tree.postpone(snap, field.revisit(snap))
        return false
    end, choose({
        act("FIELD", occupied(rescue), "rescue"),
        kept,
        when(together.on_ground, on_ground),
        enter,
    })),
}, "hunt")
