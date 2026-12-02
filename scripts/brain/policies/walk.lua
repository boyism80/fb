local data    = require("brain.data.combat")
local combat  = require("brain.policies.combat")
local escort  = require("brain.policies.escort")
local ground  = require("brain.policies.ground")
local party   = require("brain.policies.party")
local traffic = require("brain.policies.traffic")
local value   = require("brain.policies.value")

local M = {}

-- A walk is no proposal while 차폐 roots me: the server turns down every step I send until it is over (move handler,
-- spell 4005), and what I do in its place is the next thing worth doing from where I stand. Proposed all the same, a
-- 진인 under it sent a walk that was turned down between every two of its casts for the 21s (offline profile wppp seed
-- 7, 278-296s, run 20261125-060404).
function M.rooted(snap)
    return combat.covered(snap) > 0
end

-- Nor is a walk of my own a proposal while a plan moves me: I keep the tile my part left me on until every bot of
-- the plan has walked its part, and walk only the steps of the plan, or off the ground (user 11-26: the plan stops my
-- steps and nothing else).
function M.held(snap, facts, name)
    return name ~= "TRAFFIC" and name ~= "ESCAPE" and traffic.underway(snap, facts)
end

function M.stopped(snap, facts, name, action)
    if action.kind ~= ACTION.MOVE then
        return nil
    end
    if action.dest ~= nil and value.recoiling(snap, facts, action.dest) then
        return "recoiling", snap.record.memory.fleeing.ends - snap.now
    elseif M.held(snap, facts, name) then
        return "plan_held"
    else
        return nil
    end
end

-- The vanguard's walk on a hunting floor keeps the crew within walking reach, and that is decided here once:
-- a walk away from a crewmate goes only as far as keeps it within walking reach, and with nothing left the
-- vanguard waits (leashed) for the crew to close in. A leader that walked the long way round a wall left its
-- poet behind and died alone 15 tiles away (WA+PO 세작, 534-546s). Stopping the walk midway instead made the
-- vanguard and its crew wait for each other: the crew walked on to where the vanguard was going while the
-- vanguard waited where it stopped (offline RO+PO 흉가 and trio scenes, run 08:53). A walk toward a crewmate
-- is never held back, and a crewmate out of sight is measured from the spot it last posted. One with no
-- walk to me is not waited for: it cannot come, and the rally takes the group to it. A step of a traffic plan
-- is never held back either: the bots of the plan wait on it, so a crewmate held by the plan cannot close in.
-- Held, the warrior waited for its rogue 7 steps off while the rogue waited for the warrior's next step, and
-- the crew of four stood 145s on 국내백륜동 (online 20261115-125736, 13:00:41-13:03:06).
-- The reach held is a healer's: a crewmate that heals keeps me in its heals while one of them stays within reach,
-- and a striker fends for itself. Held to every crewmate within reach, a 검황 among five 진선 healing as they
-- walked took a step at a time to the next floor, waiting between steps, 27% of its time on the floor, and struck in
-- 10% of it (online 20261120-205544; user 11-21: the wait for the crew is a shackle, strikers kill what they see
-- and go on).
-- A step off the mob I fight is bound where its tile is chosen (spacing.place: the sight of the strikers and of the
-- crewmates that cannot walk), so it is not held here: held, a 전사 of 63 whose place gave it a tile off the mob it
-- fought waited on it and neither stepped nor swung (replay of sim1_180 at 219.5s, stage supply seed 24 of the offline
-- corpus 20261127-061145-sim, with that tile offered; user 11-29: strikers are free of the crew's reach and the others
-- follow).
function M.leash(snap, facts, name, action)
    if action.kind ~= ACTION.MOVE or action.dest == nil or action.dest.x == nil or action.dest.map ~= snap.world.map or action.dest.traffic ~= nil or action.dest.engaged == true or name == "ESCAPE" or name == "REVIVE" or party.vanguard_name(snap, facts) ~= snap.self.name or ground.floor_at(snap.world.map) == nil then
        return nil
    end
    local here  = { x = snap.world.x, y = snap.world.y }
    local there = { x = action.dest.x, y = action.dest.y }
    local leg   = nil
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil and require("brain.policies.score").healer(member, facts) then
            local ally  = facts.ally(member.self.name)
            local spot  = ally ~= nil and ally.x ~= nil and ally or member.world
            local mate  = { self = member.self, world = { map = snap.world.map, x = spot.x, y = spot.y } }
            local steps = escort.steps(snap, facts, mate, { here, there })
            local held  = math.huge
            if type(steps[1]) == "number" and type(steps[2]) == "number" and steps[2] > steps[1] then
                held = escort.reach() - steps[1]
            end
            leg = math.max(leg or -math.huge, held)
        end
    end
    return leg ~= math.huge and leg or nil
end

-- A walk of one who holds a heal it can cast while a crewmate or itself lacks hp goes no farther than to where its
-- next cast is ready, and the walk after it is decided there: a cast is made between two steps of a walk, and a walk
-- taken whole holds every heal till its end. Taken whole, two 진선 walking after their 검성 cast nothing for 2s and
-- more 26 and 25 times in nine minutes, 131s and 118s of it, while their 검성 fell twice (online 20261201-133714;
-- user 12-01: a poet casts without rest, whatever it casts). Cut for any spell at hand, a 검성's every walk to its
-- crew was two steps, as 백열장 is always at hand (brain unit test, vanguard walks). A walk off a hunting floor, or
-- to another map, is the crew's travel, left whole: cut, a pair crossing its hub to a door took another way in
-- (brain unit test, hub jump).
function M.cadence(snap, facts, name, action)
    if action.kind ~= ACTION.MOVE or action.dest == nil or action.dest.map ~= snap.world.map or action.dest.traffic ~= nil or action.dest.engaged == true or action.dest.placed == true or
        name == "ESCAPE" or ground.floor_at(snap.world.map) == nil then
        return nil
    end
    local short = (snap.self.hp or 0) < (snap.self.max_hp or 0)
    for _, member in ipairs(party.members(snap)) do
        short = short or (member.self.ghost == false and member.world.map == snap.world.map and (member.self.hp or 0) < (member.self.max_hp or 0))
    end
    local castable = false
    for _, learned in ipairs(short and snap.spells or {}) do
        local spell = require("brain.data.spells").spells[learned.name]
        castable    = castable or
        (spell ~= nil and spell.role == "HEAL" and type(spell.mp or 0) == "number" and (spell.mp or 0) <= (snap.self.mp or 0) and combat.ready(snap, learned.name))
    end
    if castable == false then
        return nil
    end
    local wait = combat.cooldown(snap)
    return math.max(1, math.ceil((wait > 0 and wait or combat.cast(snap)) / (snap.pace.step or data.walk)))
end

-- A walk takes a way round what stands in it only while that way is no longer than the crew's reach, the gap
-- at which it still counts as together, and than the steps I have already stood blocked: past that the walker
-- goes up to what blocks it and tells me, a mob is fought and a crewmate steps aside (together.make_way). Left
-- to the walker, any way round was taken at once: with a skeleton in a one-tile neck of 흉가 93 a rogue and a
-- poet walked the 72 steps round the floor while their warrior fought at the neck, and the three were apart
-- 148s of 720 over six 2-minute seeds (offline scene profile trio on 흉가 93, run 00:44). Held to two steps, a
-- warrior stopped at a doorway its crew stood in that it passes in four (offline profile trio rooted seed 6,
-- 320-740s, run 22:38). A step of an untangling plan takes no way round: taken round the bot it waited on, a mage
-- left its part of the plan and the way to 흑해골굴 from 국내성 was untangled again and again (online 174502).
function M.leeway(snap, dest)
    local blocked = snap.record.memory.blocked
    local waited  = party.stuck(snap, 0) and (snap.now - (blocked.since or blocked.at)) // (snap.pace.step or data.walk) or 0
    return dest.traffic ~= nil and 0 or escort.reach() + waited
end

return M
