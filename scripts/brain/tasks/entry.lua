local data     = require("brain.data.combat")
local escort   = require("brain.policies.escort")
local ground   = require("brain.policies.ground")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local thirst   = require("brain.policies.thirst")
local muster   = require("brain.tasks.muster")
local rest     = require("brain.tasks.rest")
local gather   = require("brain.tasks.gather")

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
local function stage(target, hunting, ready)
    local stages = setmetatable({}, { __mode = "k" })

    -- The exit is reached in walking steps, as the rally is, and a crewmate is gathered there by its walk to me
    -- (below, and gather.cross_after): four tiles off in a straight line, the stairs of 흉가 93 are 26
    -- steps round a wall from the passage west of them, and a warrior that counted itself there set its crew
    -- crossing from the passage. Each took its own way through the one-tile necks, a skeleton in a neck sent whoever
    -- looked then round the floor the other way, and the three were apart 11-32s seven times (offline profile trio
    -- seeds 3, 4 and 7 and profile trio rooted seed 3, run 22:02).
    -- The walk toward it goes the same way and stops as many steps short, not on reaching a tile beside it: let end
    -- beside it, a mage one tile north of the door of 천상계제이계 at 632 (11,29), which is entered from the other
    -- side, counted itself far, walked, was already there, and did so 14,000 times in ten minutes (online 184023), and
    -- its crewmate following it did the same at the tile west of it (follow_entry, online 192020).
    local function seen(snap, facts)
        local known = stages[snap]
        if known == nil then
            local maps   = target(snap, facts)
            local route  = facts.route(maps)
            local exit   = route ~= nil and route.path ~= nil and route.path[1] or nil
            known        = { maps = maps, exit = exit ~= nil and exit.x ~= nil and exit or nil }
            known.far    = known.exit ~= nil and gather.walk(snap, facts, snap, known.exit) or nil
            stages[snap] = known
        end
        return known
    end

    local function no_exit(snap, facts)
        return seen(snap, facts).exit == nil
    end

    local function far_off(snap, facts)
        return seen(snap, facts).far > data.adjacent
    end

    -- The wait there for the crew is told (gathering), so a crewmate farther off than gathered counts walks to where
    -- I wait, as each member walks to the entrance coming in from outside (follow_entry): told to no one, a 도적 nine
    -- steps from its 전사 at the way off 사마귀굴 414 waited for the 전사 to walk on while the 전사 waited for it within
    -- eight, and the three stood 183s (offline profile trio seed 19, 297-480s, run 20261126-021227). It is its own
    -- word, not the leash's: the leash also keeps a crewmate under blows from stepping off them (together step_off),
    -- which a wait at the way on does not ask for.
    local function unready(snap, facts)
        local known = seen(snap, facts)
        local spot  = hunting == true and snap.world or known.exit
        return ready(snap, facts, known.maps, { map = snap.world.map, x = spot.x, y = spot.y }, hunting) == false
    end

    local function onward(snap, facts)
        return { kind = ACTION.MOVE, dest = { maps = seen(snap, facts).maps } }
    end

    local function to_exit(snap, facts)
        local known = seen(snap, facts)
        return {
            kind = ACTION.MOVE,
            dest = {
                map = snap.world.map,
                x = known.exit.x,
                y = known.exit.y,
                range = 0,
                steps = math.min(hunting and escort.leg() or known.far, known.far - data.adjacent)
            }
        }
    end

    local function off_way(snap, facts)
        return gather.waiting(snap, facts, seen(snap, facts).exit)
    end

    local function gather()
        return { kind = ACTION.HOLD, gathering = hunting == true or nil }
    end

    return {
        no_exit = no_exit,
        far_off = far_off,
        unready = unready,
        onward = onward,
        to_exit = to_exit,
        off_way = off_way,
        gather = gather,
    }
end

-- The vanguard leads the group in from the entrance whoever leads the group, the leader without one named (user 11-14:
-- the vanguard always goes in first).
local function leads_entry(snap, facts)
    local name = party.vanguard_name(snap, facts)
    return name == snap.self.name or (name == nil and party.leads(snap))
end

local function off_gate(snap, facts)
    return snap.world.map ~= party.entry_gate(snap, facts, party.plan(snap, facts))
end

local function to_gate(snap, facts)
    return { kind = ACTION.MOVE, dest = { maps = { party.entry_gate(snap, facts, party.plan(snap, facts)) } } }
end

local function first_floor(snap, facts)
    return { party.plan(snap, facts).floors[1].map }
end

local function entry_ready(snap, facts, maps, spot, hunting)
    return (party.leads(snap) and muster.gathered or ordered)(snap, facts, maps, spot, hunting)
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

local entries = setmetatable({}, { __mode = "k" })

local function entry(snap, facts)
    local known = entries[snap]
    if known == nil then
        local plan    = party.plan(snap, facts)
        known         = {
            plan = plan,
            lead = party.vanguard(snap, facts) or party.leader(snap),
            first = plan.floors[1].map
        }
        entries[snap] = known
    end
    return known
end

local function regate(snap, facts)
    local known = entry(snap, facts)
    if known.regate == nil then
        known.regate = party.entry_gate(snap, facts, known.plan)
    end
    return known.regate
end

local function no_lead(snap, facts)
    local lead = entry(snap, facts).lead
    return lead == nil or lead.world.x == nil
end

local function lead_outside(snap, facts)
    return ground.floor_at(entry(snap, facts).lead.world.map) == nil
end

local function outbound(snap, facts)
    return party.outbound(snap, regate(snap, facts))
end

local function off_regate(snap, facts)
    return snap.world.map ~= regate(snap, facts)
end

local function to_regate(snap, facts)
    return { kind = ACTION.MOVE, dest = { maps = { regate(snap, facts) } } }
end

local function outer_door(snap, facts)
    local known = entry(snap, facts)
    if known.outer == nil then
        local lead  = known.lead
        local gate  = regate(snap, facts)
        local from  = lead.world.map == gate and
            { map = lead.world.map, x = lead.world.x, y = lead.world.y, level = lead.self.level } or nil
        known.outer = doorway(facts, known.first, gate, from) or false
    end
    return known.outer or nil
end

-- Gone from sight, the vanguard is over, and the crew goes in on what it posts from the landing (party.crossable,
-- below) rather than on the profile it left at the door.
local function lead_crossed(snap, facts)
    local door = outer_door(snap, facts)
    return door ~= nil and crossed(snap, facts, entry(snap, facts).lead, door)
end

local function doorless(snap, facts)
    return outer_door(snap, facts) == nil
end

local function lead_apart(snap, facts)
    local lead = entry(snap, facts).lead
    return lead.world.map ~= regate(snap, facts) or
        math.abs(lead.world.x - snap.world.x) + math.abs(lead.world.y - snap.world.y) <= data.adjacent
end

local function to_lead_spot(snap, facts)
    local lead = entry(snap, facts).lead
    return {
        kind = ACTION.MOVE,
        dest = { map = regate(snap, facts), x = lead.world.x, y = lead.world.y, range = data.adjacent }
    }
end

local function off_outer(snap, facts)
    return gather.waiting(snap, facts, outer_door(snap, facts))
end

local function outer_far(snap, facts)
    local known = entry(snap, facts)
    if known.outer_far == nil then
        known.outer_far = gather.walk(snap, facts, snap, outer_door(snap, facts))
    end
    return known.outer_far
end

local function at_outer(snap, facts)
    return outer_far(snap, facts) <= data.adjacent
end

local function to_outer(snap, facts)
    local door = outer_door(snap, facts)
    return {
        kind = ACTION.MOVE,
        dest = {
            map = regate(snap, facts),
            x = door.x,
            y = door.y,
            range = 0,
            steps = outer_far(snap, facts) - data.adjacent
        }
    }
end

local function inner_door(snap, facts)
    local known = entry(snap, facts)
    if known.inner == nil then
        local gate  = regate(snap, facts)
        known.inner = snap.world.map == gate and known.lead.world.map == known.first and
            doorway(facts, known.first, gate, nil) or false
    end
    return known.inner or nil
end

local function landing(snap, facts)
    local known = entry(snap, facts)
    local door  = inner_door(snap, facts)
    return door ~= nil and
        party.crossable(snap, facts, known.lead, { map = known.first, x = door.ax, y = door.ay }) == false
end

local function off_inner(snap, facts)
    return gather.waiting(snap, facts, inner_door(snap, facts))
end

local function inner_far(snap, facts)
    local known = entry(snap, facts)
    if known.inner_far == nil then
        known.inner_far = gather.walk(snap, facts, snap, inner_door(snap, facts))
    end
    return known.inner_far
end

local function off_inner_door(snap, facts)
    return inner_far(snap, facts) > data.adjacent
end

local function to_inner(snap, facts)
    local door = inner_door(snap, facts)
    return {
        kind = ACTION.MOVE,
        dest = {
            map = regate(snap, facts),
            x = door.x,
            y = door.y,
            range = 0,
            steps = inner_far(snap, facts) - data.adjacent
        }
    }
end

local function lead_idle_elsewhere(snap, facts)
    local lead = entry(snap, facts).lead
    return lead.world.map ~= snap.world.map and lead.heading == nil
end

local function to_lead_map(snap, facts)
    local known     = entry(snap, facts)
    local reachable = facts.route({ known.lead.world.map }) ~= nil
    return { kind = ACTION.MOVE, dest = { maps = { reachable and known.lead.world.map or known.first } } }
end

local function heading_elsewhere(snap, facts)
    local lead    = entry(snap, facts).lead
    local arrived = lead.heading == nil
    for _, map in ipairs(lead.heading or {}) do
        arrived = arrived or map == snap.world.map
    end
    return arrived == false
end

local function along_heading(snap, facts)
    return { kind = ACTION.MOVE, dest = { maps = entry(snap, facts).lead.heading } }
end

local function lead_elsewhere(snap, facts)
    return entry(snap, facts).lead.world.map ~= snap.world.map
end

-- Follow to where the leader is going, not to where it stood: on a large map a walk to the leader's
-- old tile took over a minute and ended far from the exit the leader was waiting at.
local function going_of(snap, facts)
    local lead = entry(snap, facts).lead
    return lead.going ~= nil and lead.going.map == snap.world.map and lead.going or lead.world
end

local function beside_lead(snap, facts)
    local going = going_of(snap, facts)
    return math.abs(going.x - snap.world.x) + math.abs(going.y - snap.world.y) <= data.adjacent
end

local function to_lead(snap, facts)
    local going = going_of(snap, facts)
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

local function drink_up(snap, facts)
    local doses = recovery.doses(snap, "mp")
    return #doses > 0 and
        { kind = ACTION.USE, item = rest.dose(doses, rest.mana_need(snap, facts) - (snap.self.mp or 0)) } or nil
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

return {
    claimed = claimed,
    stage = stage,
    leads_entry = leads_entry,
    off_gate = off_gate,
    to_gate = to_gate,
    first_floor = first_floor,
    entry_ready = entry_ready,
    no_lead = no_lead,
    lead_outside = lead_outside,
    outbound = outbound,
    off_regate = off_regate,
    to_regate = to_regate,
    lead_crossed = lead_crossed,
    doorless = doorless,
    lead_apart = lead_apart,
    to_lead_spot = to_lead_spot,
    off_outer = off_outer,
    at_outer = at_outer,
    to_outer = to_outer,
    landing = landing,
    off_inner = off_inner,
    off_inner_door = off_inner_door,
    to_inner = to_inner,
    lead_idle_elsewhere = lead_idle_elsewhere,
    to_lead_map = to_lead_map,
    heading_elsewhere = heading_elsewhere,
    along_heading = along_heading,
    lead_elsewhere = lead_elsewhere,
    beside_lead = beside_lead,
    to_lead = to_lead,
    solo_entry = solo_entry,
    short_of_mana = short_of_mana,
    tops_up = tops_up,
    drink_up = drink_up,
    cross_on = cross_on,
}
