local bench   = require("test.bench")
local danger  = require("crew.danger")
local field   = require("crew.field")
local legs    = require("crew.legs")
local state   = require("crew.state")
local tactics = require("crew.tactics")
local combat  = require("crew.data.combat")

local function after(me, direction)
    return me.x + field.DX[direction], me.y + field.DY[direction]
end

local function leaving()
    local crew = bench.crew(21, 21, nil, { { 0, 10, false }, { 20, 10 } })
    local lead = bench.join(crew, "lead", "warrior4", 10, 10)
    local mend = bench.join(crew, "mend", "poet4", 12, 10)
    local more = bench.join(crew, "more", "poet4", 14, 10)
    return crew, lead, mend, more
end

local function herd(crew, lead, fresh)
    local blast  = crew.blast
    crew.blaster = lead.name
    blast.bound  = blast.bound or {}
    blast.fresh  = fresh or 0
    blast.pace   = 1
    blast.dent   = blast.dent or 0
    return legs.run(crew, lead, crew.orders.lead)
end

local function circle(profile, half, mana, change)
    local walls = {}
    for y = 20 - half, 20 + half do
        walls[#walls + 1] = { 13, y }
    end
    local crew    = bench.crew(41, 41, walls)
    local me      = bench.join(crew, "me", profile, 11, 20, change)
    me.stock      = { ["동동주"] = 900 }
    local steps   = field.flow(crew.field, 15, 20)
    local start   = steps[me.y * 41 + me.x]
    local mob     = bench.mob(crew, 1, 15, 20, { damage = 119, hp = 8000, max_hp = 8000, period = 1000 })
    local gap     = start
    local turns   = 0
    local arrived = false
    for tick = 1, 60 do
        crew.now  = crew.now + crew.pace
        mob.acted = crew.now - tick % 4 * crew.pace
        me.mp     = mana(tick, me)
        bench.ready(crew)
        me.held         = 0
        local direction = legs.run(crew, me, crew.orders.me)
        if direction ~= nil then
            me.x, me.y = after(me, direction)
        end
        local left = steps[me.y * 41 + me.x]
        turns      = turns + (arrived == false and left > gap and 1 or 0)
        gap        = left
        arrived    = arrived or gap == 1
    end
    return gap, turns, start
end

local function onward(map)
    local crew  = bench.crew(21, 21, nil, { { 0, 10, false, map or 7 }, { 20, 10 } })
    local lead  = bench.join(crew, "lead", "warrior4", 10, 10)
    local mend  = bench.join(crew, "mend", "poet4", 12, 10)
    local more  = bench.join(crew, "more", "poet4", 14, 10)
    crew.onward = { map = map or 7 }
    crew.route  = function(map)
        return map
    end
    return crew, lead, mend, more
end

local function settle(spots, damage, plain, mate)
    local crew = bench.crew(21, 21)
    local me   = bench.join(crew, "me", "mage99", 10, 10)
    if mate ~= nil then
        bench.join(crew, "lead", mate, 11, 12)
        crew.dictated = "lead"
    end
    local most = 0
    for spell in pairs(plain and me.spells or {}) do
        me.spells[spell] = spell:sub(- #"'첨") ~= "'첨" or nil
    end
    for oid, spot in ipairs(spots) do
        bench.mob(crew, oid, spot[1], spot[2], { damage = damage, hp = 60000, max_hp = 60000, period = 750, acted = crew.now - oid * 250 })
    end
    for _ = 1, 24 do
        local beside = 0
        crew.now     = crew.now + crew.pace
        for _, mob in pairs(crew.mobs) do
            while crew.now >= mob.acted + mob.period do
                mob.acted = mob.acted + mob.period
            end
            beside = beside + (field.beside(mob, me) and 1 or 0)
        end
        most    = math.max(most, beside)
        me.mp   = me.max_mp
        me.held = 0
        bench.ready(crew)
        local direction = legs.run(crew, me, crew.orders.me)
        if direction ~= nil then
            me.x, me.y = after(me, direction)
        end
    end
    return most, string.format("%d,%d", me.x, me.y)
end

return {
    { "a member with nothing left after a charge does not step beside a mob to let a mate through", function()
        local legs = require("crew.legs")
        local function yields(hp, mobbed)
            local walls = {}
            for y = 0, 20 do
                walls[#walls + 1] = { 9, y }
                walls[#walls + 1] = { 11, y }
            end
            local crew = bench.crew(21, 21, walls)
            bench.join(crew, "alpha", "mage4", 10, 11)
            local me = bench.join(crew, "self", "mage4", 10, 10, { hp = hp })
            if mobbed then
                bench.mob(crew, 1, 10, 8, { aims = "self", damage = 1000, acted = crew.now - 700 })
            end
            bench.ready(crew)
            crew.lead               = "alpha"
            crew.members.alpha.want = 10 * 21 + 10
            crew.orders.self.modes  = {}
            return (legs.run(crew, me, crew.orders.self))
        end
        bench.equal(yields(100, false), 1, "nothing about")
        bench.equal(yields(100, true), nil, "beside a mob about to act")
    end },
    { "a member that must charge decides its hands and legs whatever became of its mate and the mobs", function()
        local tactics = require("crew.tactics")
        local hands   = require("crew.hands")
        local legs    = require("crew.legs")
        local hunting = require("crew.data.hunting")
        local armed   = {}
        for id, kind in pairs(hunting.mobs) do
            for _, skill in ipairs(kind.skills or {}) do
                if skill.chance > 0 and (armed[skill.shape] == nil or id < armed[skill.shape]) then
                    armed[skill.shape] = id
                end
            end
        end
        for _, profile in ipairs({ "poet4", "mage4" }) do
            for _, fate in ipairs({ "none", "alive", "dead", "elsewhere" }) do
                for _, mobs in ipairs({ "none", "front", "target", "around" }) do
                    for _, spent in ipairs({ { 100, 0 }, { 100, 1 }, { 1, 0 } }) do
                        local label    = string.format("%s mate %s mobs %s hp %g mp %g", profile, fate, mobs, spent[1], spent[2])
                        local ok, why = pcall(function()
                            local crew = bench.crew(21, 21)
                            local mate = fate ~= "none" and bench.join(crew, "alpha", "warrior4", 10, 8) or nil
                            local me   = bench.join(crew, "self", profile, 10, 10)
                            me.hp      = spent[1] == 1 and me.max_hp or spent[1]
                            me.mp      = spent[2] * me.max_mp
                            local mob  = mobs ~= "none" and bench.mob(crew, 1, 10, 9, { id = armed[mobs], aims = mate ~= nil and "alpha" or "self", face = 3 }) or nil
                            if fate == "dead" then
                                mate.dead, mate.hp = true, 0
                            elseif fate == "elsewhere" then
                                mate.elsewhere = 7
                            end
                            bench.ready(crew)
                            tactics.swings(crew, me, crew.now + 5000)
                            hands.jeopardy(crew, me, crew.orders.self)
                            hands.run(crew, me, crew.orders.self)
                            legs.run(crew, me, crew.orders.self)
                            legs.follow(crew, me, crew.orders.self)
                            bench.equal(mob == nil or mob.oid == 1, true, "mob")
                        end)
                        bench.equal(ok and "" or tostring(why), "", label)
                    end
                end
            end
        end
    end },
    { "a lead whose tiles all cost something for a healer shut in walks toward it, never to the end of its search", function()
        local crew = bench.crew(80, 9)
        local lead = bench.join(crew, "lead", "rogue4", 30, 4)
        local mend = bench.join(crew, "mend", "poet4", 40, 4)
        local more = bench.join(crew, "more", "poet4", 40, 5)
        bench.join(crew, "near", "poet4", 28, 4)
        for oid, spot in ipairs({ { 39, 4 }, { 41, 4 }, { 40, 3 }, { 39, 5 }, { 41, 5 }, { 40, 6 }, { 36, 4 } }) do
            bench.mob(crew, oid, spot[1], spot[2], { damage = 100, acted = crew.now })
        end
        lead.hp = lead.max_hp * 3 // 10
        bench.ready(crew)
        bench.equal(legs.pinned(crew, mend) and legs.pinned(crew, more), true, "both shut in")
        local step = legs.engage(crew, lead, crew.orders.lead)
        assert(step ~= nil, "it moves")
        bench.equal(after(lead, step) > 30, true, "toward them")
    end },
    { "a crew whose mob is reached only by a long way round a wall walks it, the healers staying where they see the lead", function()
        local walls = {}
        for x = 4, 29 do
            walls[#walls + 1] = { x, 3 }
            walls[#walls + 1] = { x, 4 }
        end
        local crew = bench.crew(30, 9, walls)
        local lead = bench.join(crew, "lead", "rogue4", 14, 2)
        bench.join(crew, "mend", "poet4", 16, 2)
        bench.join(crew, "more", "poet4", 16, 1)
        local mob = bench.mob(crew, 1, 14, 6, { damage = 100, acted = crew.now })
        for _ = 1, 60 do
            bench.ready(crew)
            for _, name in ipairs({ "lead", "mend", "more" }) do
                local member = crew.members[name]
                local step   = legs.run(crew, member, crew.orders[name])
                if step ~= nil then
                    member.x, member.y = after(member, step)
                end
            end
            crew.now  = crew.now + crew.pace
            mob.acted = crew.now
        end
        bench.equal(math.abs(lead.x - mob.x) + math.abs(lead.y - mob.y), 1, "beside the mob")
    end },
    { "a striker between two shut-in healers goes to one and not to the middle of them", function()
        local crew  = bench.crew(40, 9)
        local lead  = bench.join(crew, "lead", "warrior4", 18, 4)
        local ends  = { bench.join(crew, "mend", "poet4", 3, 4), bench.join(crew, "more", "poet4", 35, 4) }
        local count = 0
        for _, mend in ipairs(ends) do
            for _, tile in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
                count = count + 1
                bench.mob(crew, count, mend.x + tile[1], mend.y + tile[2], { damage = 30000, period = 2000, hp = 2000000, max_hp = 2000000, acted = crew.now })
            end
        end
        for _ = 1, 40 do
            bench.ready(crew)
            local step = legs.run(crew, lead, crew.orders.lead)
            if step ~= nil then
                lead.x, lead.y = after(lead, step)
            end
            crew.now = crew.now + crew.pace
            for _, mob in pairs(crew.mobs) do
                mob.acted = crew.now
            end
        end
        local gaps = {}
        for index, mend in ipairs(ends) do
            gaps[index] = math.abs(lead.x - mend.x) + math.abs(lead.y - mend.y)
        end
        bench.equal(math.min(gaps[1], gaps[2]) <= 7, true, "in sight of one of them")
    end },
    { "a warrior resolved on a cone steps to the tile next door where its best face clears the bar", function()
        local crew = bench.crew(30, 30)
        local lead = bench.join(crew, "lead", "warrior4", 11, 20)
        bench.join(crew, "mend", "poet4", 14, 23)
        bench.join(crew, "more", "poet4", 15, 23)
        for oid, spot in ipairs({ { 6, 20 }, { 7, 18 }, { 7, 16 }, { 10, 15 }, { 8, 18 }, { 9, 17 }, { 11, 15 }, { 10, 18 }, { 10, 17 }, { 10, 20 }, { 6, 19 }, { 7, 20 }, { 7, 19 }, { 9, 19 }, { 9, 20 }, { 8, 17 }, { 9, 18 }, { 9, 21 }, { 8, 19 }, { 10, 19 } }) do
            bench.mob(crew, oid, spot[1], spot[2], { damage = 100, acted = crew.now })
        end
        lead.ready["포효검황"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
        lead.ready["극'백호참"] = crew.now - 9600
        bench.ready(crew)
        local sweep = nil
        for _, each in ipairs(crew.orders.lead.sweeps) do
            sweep = each.spell == "극'백호참" and each or sweep
        end
        bench.equal(tactics.angle(crew, sweep, 11, 20).hits, 6, "six where it stands, short of the bar")
        bench.equal(tactics.angle(crew, sweep, 11, 19).hits, 7, "seven one tile north")
        lead.vow = { map = crew.map, spells = { ["극'백호참"] = crew.now } }
        local step = legs.run(crew, lead, crew.orders.lead)
        bench.equal(step ~= nil and table.concat({ after(lead, step) }, ","), "11,19", "steps north to fire")
    end },
    { "the counts of a cone over the ground match the best face taken tile by tile, at the edges and with a landing too", function()
        local crew = bench.crew(24, 24)
        local lead = bench.join(crew, "lead", "warrior4", 11, 20)
        for oid = 1, 24 do
            bench.mob(crew, oid, oid * 7 % 24, oid * 11 % 24, { damage = 100, acted = crew.now })
        end
        bench.ready(crew)
        local seen = 0
        for _, each in ipairs(crew.orders.lead.sweeps) do
            for _, land in ipairs({ -1, 2 }) do
                local sweep = { spell = each.spell, cone = each.cone, land = land > 0 and land or nil }
                local some  = tactics.angles(crew, sweep, 1)
                local twos  = tactics.angles(crew, sweep, 2)
                for y = 0, 23 do
                    for x = 0, 23 do
                        local best = tactics.angle(crew, sweep, x, y)
                        local hits = best ~= nil and best.hits or 0
                        seen       = seen + hits
                        bench.equal(some[y * 24 + x] or 0, hits, each.spell .. " " .. land .. " at " .. x .. "," .. y)
                        bench.equal(twos[y * 24 + x] or 0, hits >= 2 and hits or 0, each.spell .. " two at " .. x .. "," .. y)
                    end
                end
            end
        end
        bench.equal(seen > 0 and lead ~= nil, true, "something was in a cone")
    end },
    { "a cone that lands beyond its tiles is out of the question with a wall on the way, though the landing is free", function()
        local cone  = { { 1, 0 }, { 2, 0 }, { 3, 0 }, { 4, 0 } }
        local sweep = { spell = "파천검무", cone = cone, land = 5 }
        local function scene(walls)
            local crew = bench.crew(24, 24, walls)
            bench.join(crew, "lead", "warrior4", 5, 10)
            bench.mob(crew, 1, 6, 10)
            bench.mob(crew, 2, 7, 10)
            bench.ready(crew)
            return tactics.angle(crew, sweep, 5, 10), tactics.angles(crew, sweep, 1)[10 * 24 + 5]
        end
        local best, hits = scene(nil)
        bench.equal(best ~= nil and best.hits, 2, "two on an open way")
        bench.equal(hits, 2, "the engine says the same")
        best, hits = scene({ { 8, 10 } })
        bench.equal(best, nil, "a wall three tiles on")
        bench.equal(hits, nil, "the engine says the same")
    end },
    { "a striker stays beside mobs that are paralysed and steps off the same mobs once they are not", function()
        local function scene(stilled)
            local crew = bench.crew(21, 21)
            local lead = bench.join(crew, "lead", "warrior63", 10, 10)
            bench.join(crew, "mend", "poet63", 10, 13)
            for oid, spot in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 9 } }) do
                local mob = bench.mob(crew, oid, spot[1], spot[2], { hp = 50000, max_hp = 50000, damage = 1500, period = 1100 })
                mob.acted = crew.now - 1000
                mob.marks = stilled and { ["마비"] = crew.now + 15000 } or nil
            end
            bench.ready(crew)
            lead.hp = lead.max_hp * 30 // 100
            bench.ready(crew)
            return legs.run(crew, lead, crew.orders.lead), lead.peril
        end
        local step, peril = scene(true)
        bench.equal(step, nil, "no step away from paralysed mobs")
        assert(peril > 0, "paralysed mobs are no peril")
        step, peril = scene(false)
        assert(step ~= nil, "the same mobs awake are stepped away from")
        bench.equal(peril, 0, "and are a peril")
    end },
    { "a striker whose way to its prey runs through a healer held by mobs walks around it and does not step back toward it", function()
        local walls = { { 3, 10 }, { 6, 10 } }
        for x = 0, 11 do
            walls[#walls + 1] = { x, 8 }
        end
        for y = 9, 13 do
            walls[#walls + 1] = { 0, y }
        end
        local crew = bench.crew(12, 14, walls)
        local me   = bench.join(crew, "lead", "warrior4", 3, 9)
        bench.join(crew, "mend", "poet4", 2, 9)
        bench.mob(crew, 1, 2, 10, { damage = 100 })
        bench.mob(crew, 2, 1, 9, { damage = 100 })
        bench.ready(crew)
        bench.equal(legs.engage(crew, me, crew.orders.lead), 2, "around the held healer")
        me.x = 4
        bench.ready(crew)
        assert(legs.engage(crew, me, crew.orders.lead) ~= 4, "back toward the held healer")
    end },
    { "the mob being chased stays the prey when another one is nearer", function()
        local crew = bench.crew(40, 21)
        local me   = bench.join(crew, "lead", "warrior4", 20, 10)
        local far  = bench.mob(crew, 1, 30, 10)
        local near = bench.mob(crew, 2, 14, 10)
        bench.equal(legs.quarry(crew, me), near, "nearest without a chase")
        me.chase = { oid = far.oid, x = far.x, y = far.y, steps = field.flow(crew.field, far.x, far.y) }
        bench.equal(legs.quarry(crew, me), far, "chase dropped")
        local close = bench.mob(crew, 3, 21, 11)
        bench.equal(legs.quarry(crew, me), close, "a mob one step from beside it is taken instead of the far chase")
        crew.mobs[close.oid] = nil
        bench.equal(require("crew.tactics").sought(crew, far.oid), true, "chased mob not sought")
        bench.equal(require("crew.tactics").sought(crew, near.oid), false, "other mob sought")
        crew.mobs[far.oid] = nil
        bench.equal(legs.quarry(crew, me), near, "a mob that is gone is still the prey")
    end },
    { "no mobs: the striker walks toward the post seen longest ago", function()
        local crew = bench.crew(60, 60)
        local me   = bench.join(crew, "lead", "warrior4", 4, 4)
        bench.ready(crew)
        local goal      = crew.goal
        local direction = legs.run(crew, me, crew.orders.lead)
        assert(goal ~= nil and (goal.x ~= me.x or goal.y ~= me.y), "no goal")
        local x, y  = after(me, direction)
        local steps = field.flow(crew.field, goal.x, goal.y)
        assert(steps[y * crew.field.width + x] < steps[me.y * crew.field.width + me.x], "step does not approach the post")
    end },
    { "no mobs: a post reached counts as seen and the next one is picked", function()
        local crew = bench.crew(60, 60)
        local me   = bench.join(crew, "lead", "warrior4", 4, 4)
        bench.ready(crew)
        local first = crew.goal
        me.x, me.y  = first.x, first.y
        crew.now    = crew.now + 1000
        bench.ready(crew)
        assert(crew.goal.index ~= first.index, "same post again")
    end },
    { "no mobs: a way held by a stranger gives the post up for the next one", function()
        local crew = bench.crew(60, 60)
        local me   = bench.join(crew, "lead", "warrior4", 4, 4)
        bench.ready(crew)
        local goal = crew.goal
        for direction = 1, 4 do
            local x, y                           = after(me, direction)
            crew.taken[y * crew.field.width + x] = { x = x, y = y }
        end
        bench.equal(legs.run(crew, me, crew.orders.lead), nil, "direction")
        local tactics = require("crew.tactics")
        tactics.scout(crew)
        assert(crew.goal.index ~= goal.index, "same post again")
    end },
    { "a mob no member can walk beside is not hunted, and the lead roams past it", function()
        local crew = bench.crew(40, 40, { { 37, 39 }, { 38, 39 }, { 38, 38 }, { 39, 38 } })
        local me   = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 12)
        local mob = bench.mob(crew, 1, 39, 39)
        bench.ready(crew)
        bench.equal(tactics.hunted(crew, mob), false, "walled off: not hunted")
        bench.equal(crew.goal ~= nil, true, "a post to roam to")
        bench.equal(legs.run(crew, me, crew.orders.lead) ~= nil, true, "the lead walks")
        crew.mobs[1].x, crew.mobs[1].y = 12, 10
        bench.ready(crew)
        bench.equal(tactics.hunted(crew, crew.mobs[1]), true, "in the open: hunted")
    end },
    { "a healer near a still lead with mobs across the room never steps back onto the tile it just left", function()
        local crew = bench.crew(30, 21)
        local lead = bench.join(crew, "lead", "poet35", 16, 6)
        local mend = bench.join(crew, "mend", "poet35", 12, 3)
        for y = 2, 8 do
            bench.mob(crew, y, 21, y, { damage = 100 })
        end
        bench.ready(crew)
        local trail = { mend.x .. "," .. mend.y }
        for _ = 1, 12 do
            local direction = legs.follow(crew, mend, crew.orders.mend)
            if direction ~= nil then
                mend.x, mend.y = after(mend, direction)
                trail[#trail + 1] = mend.x .. "," .. mend.y
                assert(#trail < 3 or trail[#trail] ~= trail[#trail - 2], "stepped back and forth: " .. table.concat(trail, " "))
            end
            bench.ready(crew)
        end
        assert(lead.x == 16, "the lead stayed")
    end },
    { "a member keeps its tile within its reach of the lead and steps in only past it", function()
        local crew = bench.crew(21, 21)
        bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 6)
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), 3, "past its reach: a step toward the lead")
        mend.y   = 7
        crew.now = crew.now + 1000
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "at its reach: it stays")
        mend.x   = 12
        crew.now = crew.now + 1000
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "anywhere inside its reach: it stays")
    end },
    { "a healer in reach of both tiles its lead trades between does not move as the lead steps back and forth", function()
        local crew = bench.crew(21, 21)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 7, 12)
        bench.mob(crew, 1, 12, 10, { damage = 100 })
        bench.ready(crew)
        for turn = 1, 6 do
            lead.x   = turn % 2 == 1 and 11 or 10
            crew.now = crew.now + 1000
            bench.ready(crew)
            bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "turn " .. turn)
        end
    end },
    { "no mobs: a healer walled off on the lead's side walks around the wall", function()
        local crew = bench.crew(21, 21, { { 6, 5 }, { 6, 6 }, { 5, 7 }, { 6, 7 } })
        bench.join(crew, "lead", "warrior4", 14, 10)
        local mend = bench.join(crew, "mend", "poet4", 5, 6)
        bench.ready(crew)
        local seen = {}
        for _ = 1, 8 do
            local direction = legs.run(crew, mend, crew.orders.mend)
            if direction == nil then
                break
            end
            mend.x, mend.y  = after(mend, direction)
            seen[#seen + 1] = direction
            bench.ready(crew)
        end
        bench.equal(mend.x > 6 or mend.y > 7, true, "still behind the wall after " .. table.concat(seen, ","))
    end },
    { "no mobs: the striker does not wait for a healer that is free to walk", function()
        local crew = bench.crew(60, 60)
        local me   = bench.join(crew, "lead", "warrior4", 4, 4)
        bench.join(crew, "mend", "poet4", 40, 40)
        bench.ready(crew)
        local direction = legs.run(crew, me, crew.orders.lead)
        assert(direction ~= nil, "the striker stood still")
    end },
    { "a healer whose aura is on closes to within its reach of the striker", function()
        local crew = bench.crew(40, 40)
        bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 6, 10)
        mend.spells["파력무참"] = true
        bench.mob(crew, 1, 11, 10)
        mend.buffs["파력무참"] = crew.now + 45000
        bench.ready(crew)
        local direction = legs.run(crew, mend, crew.orders.mend)
        assert(direction ~= nil, "stood out of reach with the aura on")
        for _ = 1, 8 do
            if direction == nil then
                break
            end
            mend.x, mend.y = after(mend, direction)
            bench.ready(crew)
            direction = legs.run(crew, mend, crew.orders.mend)
        end
        assert(math.max(math.abs(mend.x - 10), math.abs(mend.y - 10)) < 4, "it did not close on the striker")
    end },
    { "a striker closing on a mob lines up for its pull when that takes fewer steps than walking up", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10, { swing = 1000 })
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.join(crew, "more", "poet4", 12, 13)
        bench.mob(crew, 1, 14, 11)
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 3, "steps onto the mob's row")
        lead.y = 11
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "stands on the lane")
        lead.ready["초혼비무"], lead.ready["쇄혼비무"] = crew.now + 30000, crew.now + 30000
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 2, "walks up while both cool")
    end },
    { "a striker that cannot stand one blow acts once beside a mob, then steps away at once, not when the blow is due", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        lead.spells = {}
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.join(crew, "more", "poet4", 12, 13)
        bench.mob(crew, 1, 10, 9, { damage = 1000, acted = crew.now })
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "the blow is far off: stays in the fight")
        lead.hp = crew.orders.lead.blow
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "stays for one swing")
        lead.swung = crew.now + crew.swing
        local step = legs.run(crew, lead, crew.orders.lead)
        local x, y = lead.x + (step ~= nil and field.DX[step] or 0), lead.y + (step ~= nil and field.DY[step] or 0)
        bench.equal(step ~= nil and math.abs(x - 10) + math.abs(y - 9) > 1, true, "steps off at once")
    end },
    { "a striker short of one blow walks to the nearest tile no blow reaches before its heals make it stand one, and no farther", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        lead.spells = {}
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 1000, acted = crew.now - 500, dealt = { lead = 1 } })
        lead.hp = 1
        bench.ready(crew)
        local wait = require("crew.tactics").mended(crew, lead, crew.orders.lead)
        assert(wait > 0 and wait < crew.pace * crew.horizon, "heals reach it within the window")
        local view = danger.view(crew, "lead")
        local step = legs.run(crew, lead, crew.orders.lead)
        assert(step ~= nil, "stayed where the blow lands first")
        local x, y = lead.x + field.DX[step], lead.y + field.DY[step]
        assert(math.abs(x - 10) + math.abs(y - 9) > 1, "stepped beside the mob")
        local goal = nil
        for dx = -3, 3 do
            for dy = -3, 3 do
                local far = math.abs(dx) + math.abs(dy)
                if far > 0 and danger.at(view, 10 + dx, 10 + dy) >= crew.now + wait and (goal == nil or far < goal) then
                    goal = far
                end
            end
        end
        assert(goal ~= nil and goal <= 3, "a tile that gives the time lies within three steps")
        lead.hp = lead.max_hp
        bench.ready(crew)
        bench.equal(require("crew.tactics").mended(crew, lead, crew.orders.lead), 0, "sound again: no time needed")
    end },
    { "a striker stepping off a blow takes the side its healer keeps in sight over one as open that it does not", function()
        local crew = bench.crew(60, 40)
        local lead = bench.join(crew, "lead", "warrior4", 20, 20)
        lead.spells = {}
        bench.join(crew, "mend", "poet4", 27, 20)
        bench.mob(crew, 1, 20, 19, { acted = crew.now - 700, dealt = { lead = 1 } })
        bench.ready(crew)
        lead.swung = crew.now + crew.swing
        lead.stood = { x = 20, y = 20, at = crew.now - crew.swing }
        local step = legs.run(crew, lead, crew.orders.lead)
        assert(step ~= nil, "stood under the blow")
        assert(step ~= 4, "stepped away from its healer's sight")
    end },
    { "a striker fighting beside a mob steps onto a lane for its pull while that outweighs the swings missed", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10, { swing = 1000 })
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.join(crew, "more", "poet4", 12, 13)
        bench.mob(crew, 1, 10, 9)
        bench.mob(crew, 2, 14, 11)
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 3, "one step onto the far mob's row")
        crew.mobs[2].y = 12
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 3, "two steps off: goes while the pull outweighs the swings missed")
        lead.swing = 1e10
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "two steps off: stays when its swings are worth more")
    end },
    { "a healer with a mob beside it counts as unable to follow", function()
        local crew = bench.crew(60, 60)
        bench.join(crew, "lead", "warrior4", 4, 4)
        local mend = bench.join(crew, "mend", "poet4", 40, 40)
        bench.mob(crew, 1, 38, 40)
        bench.ready(crew)
        bench.equal(legs.pinned(crew, mend), false, "mob two tiles off")
        crew.mobs[1].x = 39
        bench.ready(crew)
        bench.equal(legs.pinned(crew, mend), true, "mob beside")
    end },
    { "no mobs: the striker walks to a member that cannot move until it sees it", function()
        local crew = bench.crew(60, 60)
        local me = bench.join(crew, "lead", "warrior4", 4, 4)
        local mend = bench.join(crew, "mend", "poet4", 40, 40)
        mend.buffs["마비"] = crew.now + 5000
        bench.ready(crew)
        bench.equal(crew.anchor.name, "mend", "anchor")
        local direction = legs.run(crew, me, crew.orders.lead)
        local x, y      = after(me, direction)
        assert(math.abs(x - mend.x) + math.abs(y - mend.y) < math.abs(me.x - mend.x) + math.abs(me.y - mend.y), "the striker must close in on the stuck member")
        me.x, me.y = 38, 38
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.lead), nil, "in sight: holds")
    end },
    { "the escape search takes a vault over the mob that walls a rogue in, only when the rogue knows it", function()
        local crew  = bench.crew(21, 21, { { 9, 10 }, { 11, 10 }, { 10, 11 } })
        local rogue = bench.join(crew, "rogue", "rogue99", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 5)
        bench.mob(crew, 1, 10, 9, { damage = 100 })
        bench.ready(crew)
        local order = crew.orders.rogue
        local view  = danger.view(crew, rogue.name)
        local worth = function()
            return 0
        end
        bench.equal(legs.plan(crew, view, rogue, worth, 1, order), nil, "no step")
        bench.equal(rogue.leap ~= nil and rogue.leap.face, 1, "vault over the mob in front")
        local hands  = require("crew.hands")
        local action = hands.escape(crew, rogue, order)
        bench.equal(action ~= nil and action.spell, "비영승보", "the hands cast the vault the legs chose")
        bench.equal(action ~= nil and action.face, 1, "facing the mob")
        legs.plan(crew, view, rogue, worth, 1, { ambush = nil })
        bench.equal(rogue.leap, nil, "no vault without the spell")
    end },
    { "a boxed rogue vaults toward open ground even when the first landings are boxed too, keeps that goal, and strikes first while a landing holds", function()
        local walls = {}
        for x = 8, 16 do
            walls[#walls + 1] = { x, 9 }
            walls[#walls + 1] = { x, 11 }
        end
        walls[#walls + 1] = { 7, 10 }
        local crew        = bench.crew(24, 21, walls)
        local rogue       = bench.join(crew, "rogue", "rogue99", 10, 10)
        bench.join(crew, "mend", "poet4", 20, 10)
        for oid, x in ipairs({ 9, 11, 13, 15 }) do
            bench.mob(crew, oid, x, 10, { damage = 100 })
        end
        bench.ready(crew)
        local order        = crew.orders.rogue
        local direction, _ = legs.run(crew, rogue, order)
        bench.equal(direction, nil, "no step")
        bench.equal(rogue.boxed, true, "boxed")
        bench.equal(rogue.leap, nil, "blows it stands: it fights where it is")
        for _, mob in pairs(crew.mobs) do
            mob.damage, mob.acted, mob.period = 60000, crew.now, 5000
        end
        bench.ready(crew)
        legs.run(crew, rogue, order)
        bench.equal(rogue.leap ~= nil and rogue.leap.face, field.toward(10, 10, 11, 10), "blows it does not stand: vault toward open ground")
        local hands = require("crew.hands")
        rogue.ready[order.strike.spell] = crew.now + 100000
        local action = hands.escape(crew, rogue, order)
        bench.equal(action ~= nil and action.spell, "비영승보", "the hands vault")
        rogue.x = 12
        bench.ready(crew)
        legs.run(crew, rogue, order)
        bench.equal(rogue.leap ~= nil and rogue.leap.face, field.toward(12, 10, 13, 10), "on toward open ground")
        rogue.x                                        = 10
        crew.mobs[2].x, crew.mobs[3].x, crew.mobs[4].x = 11, 14, 15
        rogue.ready[order.strike.spell]                = 0
        for _, mob in pairs(crew.mobs) do
            mob.acted = crew.now
            mob.period = 5000
        end
        bench.ready(crew)
        legs.run(crew, rogue, order)
        bench.equal(rogue.leap ~= nil, true, "a vault is planned")
        for _, mob in pairs(crew.mobs) do
            mob.damage = 60000
            mob.period = 1500
        end
        bench.ready(crew)
        legs.run(crew, rogue, order)
        local cost = math.floor(rogue.hp * (order.strike.cost or 0))
        bench.equal(hands.affords(crew, rogue, order, cost), true, "the landing is the tile to step to")
        local leap = rogue.leap
        rogue.leap = nil
        bench.equal(hands.affords(crew, rogue, order, cost), false, "no wall tile counts as a step")
        rogue.leap = leap
        bench.equal(hands.escape(crew, rogue, order), nil, "the strike comes first while its landing holds")
        rogue.ready[order.strike.spell] = crew.now + 100000
        action                          = hands.escape(crew, rogue, order)
        bench.equal(action ~= nil and action.spell, "비영승보", "with no strike ready the vault comes at once")
    end },
    { "a boxed rogue vaults out toward the healers that can follow it rather than toward a wider room they cannot see", function()
        local walls = {}
        for x = 12, 28 do
            walls[#walls + 1] = { x, 9 }
            walls[#walls + 1] = { x, 11 }
        end
        for x = 0, 11 do
            for y = 0, 20 do
                if y < 8 or y > 12 then
                    walls[#walls + 1] = { x, y }
                end
            end
        end
        local function vault(healers)
            local crew  = bench.crew(41, 21, walls)
            local rogue = bench.join(crew, "rogue", "rogue99", 20, 10)
            for index = 1, healers do
                bench.join(crew, "mend" .. index, "poet4", 10 - index, 10)
            end
            bench.mob(crew, 1, 19, 10, { damage = 2000 })
            bench.mob(crew, 2, 21, 10, { damage = 2000 })
            bench.ready(crew)
            legs.run(crew, rogue, crew.orders.rogue)
            return rogue.leap ~= nil and rogue.leap.face or nil
        end
        bench.equal(vault(0) ~= nil, true, "no healer: out of the pocket")
        bench.equal(vault(1), field.toward(20, 10, 19, 10), "one healer: toward it")
        bench.equal(vault(4), field.toward(20, 10, 19, 10), "four healers: toward them")
    end },
    { "a striker that reaches fewer tiles ahead of the mobs than it walks over the window closes in to strike while a strike is ready, and does not back into the dead end while none is", function()
        local function moves(walls)
            local crew = bench.crew(21, 21, walls)
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            bench.join(crew, "mend", "poet4", 6, 10)
            bench.mob(crew, 1, 9, 10, { acted = crew.now - 700 })
            bench.ready(crew)
            return legs.run(crew, lead, crew.orders.lead)
        end
        local corridor = { { 15, 10 } }
        for x = 10, 15 do
            corridor[#corridor + 1] = { x, 9 }
            corridor[#corridor + 1] = { x, 11 }
        end
        assert(moves({}) ~= nil, "open ground: it kites")
        bench.equal(moves(corridor), nil, "a dead end of four tiles behind it: it holds beside the mob to strike")
        local crew = bench.crew(21, 21, corridor)
        local lead = bench.join(crew, "lead", "warrior4", 11, 10)
        bench.join(crew, "mend", "poet4", 6, 10)
        bench.mob(crew, 1, 9, 10, { acted = crew.now - 700 })
        bench.ready(crew)
        assert(legs.run(crew, lead, crew.orders.lead) ~= 2, "backed off with a strike ready")
        for _, strike in ipairs({ crew.orders.lead.strike, table.unpack(crew.orders.lead.spares or {}) }) do
            lead.ready[strike.spell] = crew.now + crew.pace * crew.horizon
        end
        assert(legs.run(crew, lead, crew.orders.lead) ~= 2, "backed into the dead end with no strike ready and no blow due")
    end },
    { "a striker beside a mob stays for a strike it can land, waits apart while the strike cools with weak fists, and stays through with a strong weapon", function()
        local function step(swing, cools, since)
            local crew = bench.crew(40, 40)
            local lead = bench.join(crew, "lead", "warrior4", 20, 20, { swing = swing, facing = 1 })
            lead.spells = { ["백호참"] = true }
            bench.join(crew, "mend", "poet4", 20, 24)
            bench.join(crew, "more", "poet4", 22, 24)
            bench.mob(crew, 1, 20, 19, { acted = crew.now - since, dealt = { lead = 1 } })
            bench.ready(crew)
            lead.ready["백호참"] = crew.now + cools
            return legs.run(crew, lead, crew.orders.lead)
        end
        bench.equal(step(1000, 0, 0), nil, "weak fists, strike ready: stays")
        assert(step(1000, 2000, 700) ~= nil, "weak fists, strike two seconds off: stood for swings worth nothing")
        bench.equal(step(1000000, 2000, 700), nil, "strong weapon: stays for its swings")
    end },
    { "a striker stepping off a blow with an open side and a dead end takes the open side", function()
        local walls = {}
        for x = 0, 20 do
            if x ~= 9 then
                walls[#walls + 1] = { x, 9 }
            end
            walls[#walls + 1] = { x, 11 }
            if x > 12 then
                walls[#walls + 1] = { x, 10 }
            end
        end
        local crew = bench.crew(21, 21, walls)
        local lead = bench.join(crew, "lead", "warrior4", 9, 10)
        bench.join(crew, "mend", "poet4", 9, 5)
        bench.mob(crew, 1, 8, 10, { acted = crew.now - 700 })
        bench.ready(crew)
        local step = legs.run(crew, lead, crew.orders.lead)
        assert(step ~= nil, "it steps off the blow")
        assert(step ~= 2, "into the dead end")
        bench.equal(crew.taken[10 * crew.field.width + 10], nil, "no side is left shut after it")
    end },
    { "an anchor walled in by mobs the viewer can no longer see stays the anchor and pinned, one it sees freed is released", function()
        local crew = bench.crew(60, 60, { { 10, 9 }, { 9, 10 } })
        local me   = bench.join(crew, "lead", "warrior4", 12, 12)
        local mend = bench.join(crew, "mend", "poet4", 10, 10)
        bench.mob(crew, 1, 11, 10, { damage = 100 })
        bench.mob(crew, 2, 10, 11, { damage = 100 })
        crew.self = "lead"
        bench.ready(crew)
        bench.equal(crew.anchor ~= nil and crew.anchor.name, "mend", "walled in by mobs")
        me.x, me.y = 40, 40
        crew.mobs  = {}
        bench.ready(crew)
        bench.equal(crew.anchor ~= nil and crew.anchor.name, "mend", "out of sight: kept")
        bench.equal(legs.pinned(crew, mend), true, "and pinned")
        me.x, me.y = 12, 12
        bench.ready(crew)
        bench.equal(crew.anchor, nil, "back in sight with no mob beside it: released")
    end },
    { "the anchor is the stuck member nearest the striker when found, kept until it moves", function()
        local crew = bench.crew(60, 60)
        local me = bench.join(crew, "lead", "warrior4", 30, 30)
        local near = bench.join(crew, "near", "poet4", 40, 40)
        local far = bench.join(crew, "far", "poet4", 10, 10)
        near.buffs["마비"] = crew.now + 5000
        far.buffs["마비"] = crew.now + 5000
        bench.ready(crew)
        bench.equal(crew.anchor.name, "near", "nearest first")
        me.x, me.y = 12, 12
        bench.ready(crew)
        bench.equal(crew.anchor.name, "near", "kept while it stays stuck")
        near.x, near.y = 50, 50
        bench.ready(crew)
        bench.equal(crew.anchor.name, "far", "the next stuck member once it moved")
        far.buffs["마비"] = crew.now
        near.buffs["마비"] = crew.now
        bench.ready(crew)
        bench.equal(crew.anchor, nil, "released")
    end },
    { "a stuck member beside a mob stays the anchor until no mob is beside it, and holds the march", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10, false }, { 20, 10 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 4, 4)
        mend.buffs["마비"] = crew.now + 5000
        bench.mob(crew, 1, 4, 5)
        bench.mob(crew, 2, 18, 18)
        bench.ready(crew)
        bench.equal(crew.anchor.name, "mend", "anchor")
        bench.equal(crew.urge, false, "urge")
        bench.equal(crew.prey ~= nil and crew.prey[2] == true, false, "a mob out of the stuck member's sight is not hunted")
        mend.buffs["마비"] = crew.now
        bench.ready(crew)
        bench.equal(crew.anchor.name, "mend", "free but a mob beside it")
        crew.mobs[1] = nil
        bench.ready(crew)
        bench.equal(crew.anchor, nil, "released")
    end },
    { "only mobs box a member in: a member walled by bodies that are not mobs is no anchor, one walled by mobs is", function()
        local crew = bench.crew(21, 21, { { 10, 9 } })
        bench.join(crew, "lead", "warrior4", 3, 3)
        local mend = bench.join(crew, "mend", "poet4", 10, 10)
        bench.mob(crew, 4, 18, 18)
        bench.ready(crew)
        local width = crew.field.width
        for oid, spot in ipairs({ { 9, 10 }, { 11, 10 }, { 10, 11 } }) do
            crew.taken[spot[2] * width + spot[1]] = { oid = 900 + oid, x = spot[1], y = spot[2] }
        end
        tactics.leash(crew)
        bench.equal(crew.anchor, nil, "walled by bodies that are not mobs")
        bench.equal(legs.boxed(crew, mend, crew.orders.mend), false, "not boxed by bodies that are not mobs")
        bench.mob(crew, 1, 9, 10)
        bench.mob(crew, 2, 11, 10)
        bench.mob(crew, 3, 10, 11)
        bench.ready(crew)
        bench.equal(crew.anchor ~= nil and crew.anchor.name, "mend", "walled by mobs")
        bench.equal(legs.boxed(crew, mend, crew.orders.mend), true, "boxed by mobs")
    end },
    { "a striker walks round a pillar to a mob that keeps shifting behind it", function()
        local walls = {}
        for x = 9, 11 do
            for y = 5, 9 do
                walls[#walls + 1] = { x, y }
            end
        end
        local crew = bench.crew(21, 21, walls)
        local lead = bench.join(crew, "lead", "warrior4", 8, 7)
        bench.join(crew, "mend", "poet4", 7, 6)
        bench.join(crew, "more", "poet4", 7, 8)
        local mob = bench.mob(crew, 1, 13, 7, { damage = 30000, aims = "none" })
        for turn = 1, 16 do
            mob.y    = 7 + turn % 2
            crew.now = crew.now + crew.pace
            bench.ready(crew)
            local direction = legs.run(crew, lead, crew.orders.lead)
            if direction ~= nil then
                lead.x, lead.y = after(lead, direction)
            end
        end
        assert(lead.x >= 12, string.format("still at %d,%d", lead.x, lead.y))
    end },
    { "a healer that lands on a shut tile beside mobs steps off it", function()
        local crew = bench.crew(21, 21, { { 10, 10 } })
        bench.join(crew, "lead", "warrior4", 4, 10)
        local me = bench.join(crew, "mend", "poet4", 10, 10)
        bench.mob(crew, 1, 11, 10)
        bench.mob(crew, 2, 10, 11)
        bench.ready(crew)
        local direction = legs.run(crew, me, crew.orders.mend)
        assert(direction ~= nil, "no step")
    end },
    { "healers sealing the striker in a corner step into the pocket behind them", function()
        local crew = bench.crew(21, 21, { { 0, 18 } })
        bench.join(crew, "lead", "warrior4", 0, 20)
        local mend = bench.join(crew, "mend", "poet4", 2, 20)
        local more = bench.join(crew, "more", "poet4", 1, 19)
        bench.mob(crew, 1, 3, 20)
        bench.mob(crew, 2, 2, 19)
        bench.mob(crew, 3, 1, 18)
        bench.ready(crew)
        assert(crew.pocket ~= nil, "no pocket")
        local width = crew.field.width
        assert(crew.pocket[20 * width + 1] and crew.pocket[19 * width], "pocket misses the free tiles")
        local moved = 0
        for _, healer in ipairs({ mend, more }) do
            local direction = legs.run(crew, healer, crew.orders[healer.name])
            if direction ~= nil then
                local x, y = after(healer, direction)
                assert(crew.pocket[y * width + x], "stepped outside the pocket")
                moved = moved + 1
            end
        end
        assert(moved > 0, "nobody made way")
    end },
    { "a striker that can reach a mob is in no pocket", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "warrior4", 10, 16)
        bench.join(crew, "mend", "poet4", 10, 18)
        bench.mob(crew, 1, 10, 8)
        bench.ready(crew)
        bench.equal(crew.pocket, nil, "pocket")
    end },
    { "a far mob: the striker walks toward it", function()
        local crew = bench.crew()
        local me   = bench.join(crew, "lead", "warrior4", 10, 16)
        bench.mob(crew, 1, 10, 8, { aims = "other" })
        bench.ready(crew)
        local direction = legs.run(crew, me, crew.orders.lead)
        local _, y      = after(me, direction)
        assert(y < 16 or direction ~= nil, "no step toward the mob")
        bench.equal(direction, 1, "direction")
    end },
    { "a tile is held only while there is time to leave it", function()
        local crew = bench.crew()
        local me   = bench.join(crew, "lead", "warrior4", 10, 11)
        bench.mob(crew, 1, 10, 10, { acted = crew.now })
        bench.ready(crew)
        local view = danger.view(crew, "lead")
        bench.equal(legs.holds(crew, view, me, 10, 11, crew.now), true, "fresh mob")
        crew.mobs[1].acted = crew.now - 700
        view               = danger.view(crew, "lead")
        bench.equal(legs.holds(crew, view, me, 10, 11, crew.now + 100), false, "mob about to act")
    end },
    { "a tile is held with a way out as long as two beats of the fastest mob, however short the room behind", function()
        local crew = bench.crew(1, 12)
        local me   = bench.join(crew, "lead", "warrior4", 0, 8)
        bench.mob(crew, 1, 0, 11, { dealt = { lead = 1 } })
        bench.ready(crew)
        bench.equal(legs.holds(crew, danger.view(crew, "lead"), me, 0, 8, crew.now), true, "eight tiles behind")
        me.y = 4
        bench.ready(crew)
        crew.mobs[1].y = 7
        bench.equal(legs.holds(crew, danger.view(crew, "lead"), me, 0, 4, crew.now), false, "four tiles behind")
    end },
    { "beside a mob the striker stays until the last moment, then steps away", function()
        local crew = bench.crew()
        local me   = bench.join(crew, "lead", "warrior4", 10, 11)
        bench.mob(crew, 1, 10, 10, { acted = crew.now - 300 })
        bench.ready(crew)
        local direction, wake = legs.run(crew, me, crew.orders.lead)
        bench.equal(direction, nil, "direction while there is time")
        bench.equal(wake, crew.now + 450 - math.floor(danger.margin(crew, me)), "wake")
        crew.now  = wake + 1
        direction = legs.run(crew, me, crew.orders.lead)
        assert(direction ~= nil, "stayed under the blow")
        local x, y = after(me, direction)
        assert(math.abs(x - 10) + math.abs(y - 10) > 1, "stepped to a tile beside the mob")
    end },
    { "a striker never steps onto a taken tile", function()
        local crew = bench.crew()
        local me   = bench.join(crew, "lead", "warrior4", 10, 11)
        bench.join(crew, "mend", "poet4", 10, 12)
        bench.mob(crew, 1, 10, 10, { acted = crew.now - 700 })
        bench.mob(crew, 2, 9, 11, { acted = crew.now - 100 })
        bench.ready(crew)
        local direction = legs.run(crew, me, crew.orders.lead)
        if direction ~= nil then
            local x, y = after(me, direction)
            assert(crew.taken[y * crew.field.width + x] == nil, "stepped onto a taken tile")
        end
    end },
    { "a healer beside its lead with no mobs steps apart", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "warrior4", 10, 10)
        local me = bench.join(crew, "mend", "poet4", 10, 11)
        bench.ready(crew)
        local direction = legs.run(crew, me, crew.orders.mend)
        assert(direction ~= nil, "stayed beside the lead")
        local x, y = after(me, direction)
        assert(math.abs(x - 10) + math.abs(y - 10) > 1, "still beside the lead")
    end },
    { "a healer out of reach of its lead walks toward it", function()
        local crew = bench.crew(41, 41)
        bench.join(crew, "lead", "warrior4", 30, 20)
        local me = bench.join(crew, "mend", "poet4", 8, 20)
        bench.ready(crew)
        local direction = legs.run(crew, me, crew.orders.mend)
        bench.equal(direction, 2, "direction")
    end },
    { "a healer in reach and in sight of its lead with no mobs stays where it is", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "warrior4", 10, 10)
        local me = bench.join(crew, "mend", "poet4", 10, 13)
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.mend), nil, "at its reach")
        me.y     = 12
        crew.now = crew.now + 1000
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.mend), nil, "at two steps")
    end },
    { "a healer in reach does not close in onto a tile a mob reaches", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "warrior4", 10, 10)
        local me = bench.join(crew, "mend", "poet4", 10, 13)
        bench.mob(crew, 1, 10, 11)
        bench.ready(crew)
        assert(legs.run(crew, me, crew.orders.mend) ~= 1, "stepped beside the mob")
    end },
    { "a striker whose healers are all dead does not walk to a mob", function()
        local crew = bench.crew()
        local me   = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 13, { dead = true })
        bench.mob(crew, 1, 10, 4, { acted = crew.now + 100000 })
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.lead), nil, "step")
        crew.members.mend.dead = false
        bench.ready(crew)
        assert(legs.run(crew, me, crew.orders.lead) ~= nil, "a healed striker must close in")
    end },
    { "a paralysed healer out of sight draws the striker to it, and does not step itself", function()
        local crew = bench.crew(60, 60)
        local me   = bench.join(crew, "lead", "warrior4", 50, 50)
        local mend = bench.join(crew, "mend", "poet4", 10, 10)
        bench.ready(crew)
        bench.equal(crew.anchor, nil, "a free healer is no anchor")
        mend.buffs["마비"] = crew.now + 5000
        bench.ready(crew)
        local x, y = after(me, legs.roam(crew, me))
        assert(x + y < me.x + me.y, "the striker must walk to the healer")
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "healer step")
    end },
    { "a healer under the cover that roots its caster draws the striker until it ends", function()
        local crew = bench.crew(60, 60)
        local me = bench.join(crew, "lead", "warrior4", 50, 50)
        local mend = bench.join(crew, "mend", "poet4", 10, 10)
        mend.buffs["차폐"] = crew.now + 5000
        bench.ready(crew)
        bench.equal(crew.anchor.name, "mend", "anchor")
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "healer step")
        mend.buffs["차폐"] = crew.now
        bench.ready(crew)
        bench.equal(crew.anchor, nil, "the cover ended")
    end },
    { "a striker whose healers are all dead walks to the exit and steps out through it", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10 } })
        local me   = bench.join(crew, "lead", "warrior4", 5, 10)
        bench.join(crew, "mend", "poet4", 10, 13, { dead = true, away = true })
        bench.ready(crew)
        bench.equal(crew.orders.lead.retreat, true, "retreat")
        bench.equal(legs.run(crew, me, crew.orders.lead), 4, "toward the exit")
        me.x = 1
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.lead), 4, "through the exit")
    end },
    { "healers whose striker is dead leave by the exit that leads off the hunting floors", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10, false }, { 20, 10 } })
        bench.join(crew, "lead", "warrior4", 10, 8, { dead = true, away = true })
        local mend = bench.join(crew, "mend", "poet4", 5, 10)
        bench.ready(crew)
        bench.equal(crew.orders.mend.retreat, true, "retreat")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 2, "toward the safe exit")
    end },
    { "the healer told to raise walks back into sight of the body", function()
        local crew = bench.crew(21, 21, { { 9, 12 }, { 10, 12 }, { 11, 12 } })
        bench.join(crew, "lead", "warrior4", 10, 10, { dead = true })
        local mend = bench.join(crew, "mend", "poet4", 10, 14)
        bench.mob(crew, 1, 2, 2)
        bench.ready(crew)
        bench.equal(crew.raises.mend, "lead", "raises")
        local direction = legs.run(crew, mend, crew.orders.mend)
        assert(direction ~= nil, "stood out of sight of the body")
    end },
    { "a whole crew does not retreat", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10 } })
        bench.join(crew, "lead", "warrior4", 5, 10)
        bench.join(crew, "mend", "poet4", 6, 12)
        bench.ready(crew)
        bench.equal(crew.orders.lead.retreat, false, "lead")
        bench.equal(crew.orders.mend.retreat, false, "healer")
    end },
    { "an exit that does not let a member through is given up for the one beside it", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10 }, { 0, 11 } })
        local me   = bench.join(crew, "lead", "warrior4", 0, 10)
        bench.join(crew, "mend", "poet4", 10, 13, { dead = true, away = true })
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.lead), nil, "waits on the exit first")
        crew.now = crew.now + 2 * crew.pace
        bench.equal(legs.run(crew, me, crew.orders.lead), 2, "steps back")
        me.x = 1
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.lead), 3, "moves to the next door")
        me.y = 11
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.lead), 4, "takes the next exit")
    end },
    { "a door tried for two paces without leaving is given up for the one beside it", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10 }, { 0, 11 } })
        local me   = bench.join(crew, "lead", "warrior4", 1, 10)
        bench.join(crew, "mend", "poet4", 10, 13, { dead = true, away = true })
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.lead), 4, "first try")
        crew.now = crew.now + 2 * crew.pace
        bench.equal(legs.run(crew, me, crew.orders.lead), 3, "moves to the next door")
    end },
    { "a striker gathering for its blast walks toward the door onward only while new mobs are expected there", function()
        local crew, lead = onward()
        bench.mob(crew, 1, 12, 10, { dealt = { lead = 1 }, period = 100000 })
        bench.ready(crew)
        crew.blast = { spell = "포효검황", held = 1, since = 0, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = { [1] = true } }
        bench.equal(herd(crew, lead, 0) ~= 4, true, "none expected: no step away from the mob it holds")
        bench.equal(herd(crew, lead, 1), 4, "one expected a step: toward the door")
    end },
    { "a striker seeking for its blast walks on ahead of the mobs that follow it, not back among them", function()
        local crew, lead = onward()
        bench.mob(crew, 1, 12, 10, { dealt = { lead = 1 }, period = 100000 })
        bench.mob(crew, 2, 12, 11, { dealt = { lead = 1 }, period = 100000 })
        bench.mob(crew, 3, 13, 10, { dealt = { lead = 1 }, period = 100000 })
        bench.ready(crew)
        crew.blast = { spell = "포효검황", held = 3, since = 0, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = { [1] = true, [2] = true, [3] = true } }
        bench.equal(herd(crew, lead, 1), 4, "toward the door, away from its mobs")
    end },
    { "a striker seeking for its blast does not walk a mob that follows it out of its reach", function()
        for _, case in ipairs({ { 17, 4 }, { 18, nil } }) do
            local crew, lead = onward()
            bench.mob(crew, 1, case[1], 10, { dealt = { lead = 1 }, period = 100000 })
            bench.ready(crew)
            crew.blast = { spell = "포효검황", held = 1, since = 0, fresh = 1, pace = 1000, dent = 0, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = { [1] = true } }
            bench.equal(herd(crew, lead, 1) == 4, case[2] == 4, "mob at " .. case[1])
        end
    end },
    { "an owner of a blast does not walk through a wall tile it could not leave again before the mobs close it", function()
        for _, case in ipairs({ { 1, true }, { 9, false } }) do
            local crew, lead = onward()
            lead.x, lead.y   = 1, 5
            bench.mob(crew, 1, case[1], 6, { period = 500, acted = crew.now - 500 })
            bench.mob(crew, 2, case[1], 4, { period = 500, acted = crew.now - 500 })
            bench.ready(crew)
            local clear = legs.sealed(crew, { bound = { [1] = true, [2] = true } }, tactics.roomy(crew.field), 2 * crew.horizon * crew.pace)
            local taken = legs.narrows(crew, lead, clear)
            bench.equal(taken[5 * crew.field.width] ~= nil, case[2], "the wall tile beside it with mobs at " .. case[1])
            bench.equal(taken[7 * crew.field.width + 1], nil, "an open tile")
        end
    end },
    { "an owner of a blast already on a closing wall tile may leave along the wall toward the way out, and not deeper in", function()
        local crew, lead = onward()
        lead.x, lead.y   = 0, 5
        local width      = crew.field.width
        local taken      = legs.narrows(crew, lead, { [5 * width] = 100, [6 * width] = 100 + crew.pace, [4 * width] = 100 })
        bench.equal(taken[6 * width], nil, "toward the way out")
        bench.equal(taken[4 * width] ~= nil, true, "deeper in")
    end },
    { "an owner whose plan has weighed what it holds and still seeks walks on, and one whose plan has not keeps its mob", function()
        for _, case in ipairs({ { true, true }, { false, false } }) do
            local crew, lead = onward()
            bench.mob(crew, 1, 18, 10, { dealt = { lead = 1 }, period = 100000 })
            bench.ready(crew)
            crew.blast = { spell = "포효검황", held = 1, since = 0, seek = case[1], rest = crew.horizon * crew.pace, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = { [1] = true } }
            bench.equal(herd(crew, lead, 1) == 4, case[2], "seeks: " .. tostring(case[1]))
        end
    end },
    { "an owner seeking for its blast walks on from a mob it holds while that mob is paralysed, and keeps it once it wakes", function()
        for _, case in ipairs({ { 20000, true }, { -1, false } }) do
            local crew, lead = onward()
            bench.mob(crew, 1, 18, 10, { dealt = { lead = 1 }, period = 100000 })
            bench.ready(crew)
            crew.mobs[1].still = crew.now + case[1]
            crew.blast = { spell = "포효검황", held = 1, since = 0, fresh = 1, pace = 1000, dent = 0, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = { [1] = true } }
            bench.equal(herd(crew, lead, 2) == 4, case[2], "a mob still for " .. case[1])
        end
    end },
    { "an owner seeking for its blast leaves a paralysed follower that wakes soon enough to come back, and not one still for the rest of the gathering", function()
        for _, case in ipairs({ { 1000, true }, { 19000, false } }) do
            local crew, lead = onward()
            bench.mob(crew, 1, 18, 10, { dealt = { lead = 1 }, hp = 100000000, period = 100 })
            bench.ready(crew)
            crew.mobs[1].still = crew.now + case[1]
            crew.blast = { spell = "포효검황", held = 1, since = 0, cost = 1000, ahead = 10000, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = { [1] = true } }
            bench.equal(herd(crew, lead, 0.06) == 4, case[2], "a mob still for " .. case[1])
        end
    end },
    { "an owner seeking for its blast leaves a paralysed follower early in the gathering, and keeps it once too little of the gathering is left", function()
        for _, case in ipairs({ { 20000, true }, { 1000, false } }) do
            local crew, lead = onward()
            bench.mob(crew, 1, 18, 10, { dealt = { lead = 1 }, hp = 100000000, period = 100 })
            bench.ready(crew)
            crew.mobs[1].still = crew.now + 6000
            crew.blast = { spell = "포효검황", held = 1, since = 0, cost = 1000, ahead = case[1], way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = { [1] = true } }
            bench.equal(herd(crew, lead, 0.06) == 4, case[2], case[1] .. " of the gathering left")
        end
    end },
    { "an owner seeking for its blast does not count on a paralysed mob that never followed it", function()
        local crew, lead, mend, more = onward()
        mend.x, more.x               = 9, 8
        bench.mob(crew, 1, 18, 10, { hp = 100000000, period = 100 })
        bench.ready(crew)
        crew.mobs[1].still = crew.now + 1000
        crew.blast = { spell = "포효검황", held = 1, since = 0, floor = { time = 20000 }, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = {} }
        bench.equal(herd(crew, lead, 0.06) == 4, false, "it stays where it stands")
    end },
    { "an owner seeking for its blast is held by a mate that cannot step, not by one with a mob beside it and room to walk", function()
        for _, case in ipairs({ { 0, true }, { 20000, false } }) do
            local crew, lead, mend, more = onward()
            more.x, more.y = 14, 10
            mend.x, mend.y = 11, 10
            bench.mob(crew, 1, 14, 11, { period = 1000 })
            bench.ready(crew)
            more.held = crew.now + case[1]
            crew.blast, crew.blaster =
                { spell = "포효검황", held = 1, since = 0, cost = 1000, ahead = 0, fresh = 1, pace = 10000, dent = 0, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = {} },
                lead.name
            bench.equal(legs.run(crew, lead, crew.orders.lead) == 4, case[2], "a mate held for " .. case[1])
        end
    end },
    { "mates of a caster gathering for its blast go out to where no mob was seen yet, each its own way, and never past the caster's screen", function()
        for _, case in ipairs({ { true, 0.05, true }, { false, 0.05, true }, { true, 0, false } }) do
            local crew = bench.crew(61, 61)
            local lead = bench.join(crew, "lead", "warrior4", 30, 30)
            local mend = bench.join(crew, "mend", "poet4", 28, 30)
            local more = bench.join(crew, "more", "poet4", 32, 30)
            bench.join(crew, "keep", "poet4", 30, 32)
            bench.mob(crew, 1, 31, 28, { dealt = { lead = 1 }, period = 1000 })
            local shown, count = {}, 0
            for _, member in pairs(crew.members) do
                count = count + tactics.reveal(crew.field, shown, shown, member.x, member.y)
            end
            local far    = { mend = 0, more = 0 }
            local apart  = 0
            for _ = 1, 24 do
                crew.now = crew.now + crew.pace
                crew.blast = nil
                bench.ready(crew)
                crew.blaster = lead.name
                crew.known = { shown = shown, share = 1, density = case[2] }
                crew.blast = { spell = "포효검황", held = 1, since = 0, mana = lead.max_mp, seek = case[1], floor = { goal = 20, time = 60000, slow = 1000, life = 1000000, keen = 1 }, bound = { [1] = true } }
                for _, me in ipairs({ mend, more }) do
                    me.held         = 0
                    local direction = legs.run(crew, me, crew.orders[me.name])
                    if direction ~= nil then
                        me.x, me.y = after(me, direction)
                    end
                    bench.equal(field.sees(crew.field, lead.x, lead.y, me.x, me.y), true, me.name .. " stays on the caster's screen")
                    far[me.name] = math.max(far[me.name], math.abs(me.x - lead.x), math.abs(me.y - lead.y))
                end
                apart = math.max(apart, math.abs(mend.x - more.x) + math.abs(mend.y - more.y))
            end
            local label = "seek " .. tostring(case[1]) .. " density " .. case[2] .. " far " .. far.mend .. "/" .. far.more .. " apart " .. apart
            bench.equal(math.min(far.mend, far.more) >= 6, case[3], label)
            bench.equal(apart >= 10, case[3], label)
        end
    end },
    { "a mate bringing mobs to its caster keeps them in sight after the caster settled on its blast, as before", function()
        for _, fired in ipairs({ false, true }) do
            local crew = bench.crew(40, 61)
            local lead = bench.join(crew, "lead", "warrior4", 20, 45)
            local mend = bench.join(crew, "mend", "poet4", 20, 31)
            local herd = {}
            for index = 1, 5 do
                herd[index] = bench.mob(crew, index, 16 + index, 26, { period = 800 })
            end
            local lost = 0
            for tick = 1, 24 do
                crew.now   = crew.now + crew.pace
                crew.blast = nil
                bench.ready(crew)
                crew.blaster = lead.name
                crew.known   = { shown = {}, share = 1, density = 0 }
                crew.blast   = { spell = "포효검황", held = 1, since = 0, mana = lead.max_mp, fire = fired, floor = { goal = 20, time = 60000, slow = 800, life = 1000000, keen = 1 }, bound = {} }
                mend.held    = 0
                local direction = legs.run(crew, mend, crew.orders.mend)
                if direction ~= nil then
                    mend.x, mend.y = after(mend, direction)
                end
                for _, mob in ipairs(tick % 3 == 0 and herd or {}) do
                    if field.sees(crew.field, mob.x, mob.y, mend.x, mend.y) == false then
                        lost = lost + 1
                    elseif mob.y < mend.y - 1 then
                        mob.y = mob.y + 1
                    end
                end
            end
            bench.equal(lost, 0, "settled " .. tostring(fired) .. ", mate at " .. mend.x .. "," .. mend.y)
        end
    end },
    { "a striker waiting for a straggler walks on once a mob can step into its way onward", function()
        for _, case in ipairs({ { 8, 7, true }, { 9, 9, false } }) do
            local crew, lead = onward()
            bench.mob(crew, 1, 18, 10, { dealt = { lead = 1 }, period = 100000 })
            bench.mob(crew, 2, case[1], case[2], { dealt = { lead = 1 }, period = 100000 })
            bench.ready(crew)
            crew.blast = { spell = "포효검황", held = 2, since = 0, fresh = 1, pace = 1000, dent = 0, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7), bound = { [1] = true, [2] = true } }
            bench.equal(require("crew.legs").closing(crew, lead, crew.blast.trail.steps), case[3] == false, "closing with a mob at " .. case[1] .. "," .. case[2])
            bench.equal(herd(crew, lead, 1) ~= 4, case[3], "waits with a mob at " .. case[1] .. "," .. case[2])
        end
    end },
    { "a cell must be left before the pack shuts its way out, and never when the way out stays open", function()
        local crew  = bench.crew(9, 3,
            { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 }, { 5, 0 }, { 6, 0 }, { 7, 0 }, { 8, 0 }, { 0, 2 }, { 1, 2 }, { 2, 2 }, { 3, 2 }, { 4, 2 }, { 5, 2 }, { 6, 2 }, { 7, 2 }, { 8, 2 } })
        local goals = { 4 }
        local pack  = { { x = 0, y = 1, period = 1000, acted = 0 } }
        local last  = field.sealing(crew.field, goals, pack, 0, 250, 100000)
        bench.equal(last[1 * 9 + 5], 3750, "beyond the way out: through it before the mob is there")
        bench.equal(last[1 * 9 + 8], 3000, "farther in: a pace sooner for every step")
        bench.equal(last[1 * 9 + 3], 3750, "on the mob's side")
        bench.equal(field.sealing(crew.field, goals, {}, 0, 250, 100000)[1 * 9 + 8], nil, "nobody to shut it")
        bench.equal(field.sealing(crew.field, goals, { { x = 4, y = 1, period = 1000, acted = 0 } }, 0, 250, 100000)[1 * 9 + 8], 0, "shut already")
        bench.equal(field.sealing(crew.field, goals, { { x = 0, y = 1, period = 1000, acted = 0, still = 5000 } }, 0, 250, 100000)[1 * 9 + 8], 8000, "a mob that stands still first")
        bench.equal(field.sealing(crew.field, goals, { { x = 0, y = 1, period = 1000, acted = 100 } }, 1000, 250, 100000)[1 * 9 + 8], 2100, "a mob about to move")
    end },
    { "a blast that reaches a box finds less ground by a wall, one that reaches the screen finds the screen", function()
        local ground = bench.crew(30, 30).field
        local box    = { x = 6, y = 5 }
        bench.equal(field.standable(ground, 15, 15, box), 1, "in the open")
        bench.equal(field.standable(ground, 29, 15, box), 7 / 13, "with a wall behind")
        bench.equal(field.standable(ground, 29, 29, box), 42 / 143, "in a corner")
        bench.equal(field.standable(ground, 29, 29, combat.sight, true), 1, "the screen is moved inward at the edge")
    end },
    { "a striker gathering for its blast leaves a corner before the pack shuts it, unless nothing more is to be met", function()
        for _, case in ipairs({ { 20, true }, { 0, false } }) do
            local crew = bench.crew(30, 30)
            local lead = bench.join(crew, "lead", "warrior4", 27, 27)
            for index, spot in ipairs({ { 19, 20 }, { 19, 22 }, { 19, 24 }, { 19, 26 }, { 19, 28 }, { 20, 18 }, { 22, 17 } }) do
                bench.mob(crew, index, spot[1], spot[2], { dealt = { lead = 1 } })
            end
            bench.ready(crew)
            local bound = {}
            for oid in pairs(crew.mobs) do
                bound[oid] = true
            end
            local spot                                      = { 28 * 30 + 28 }
            crew.blast                                      = { spell = "포효검황", held = 6, coming = 7, since = 0, dent = 0, more = case[1], nigh = 0, bound = bound, trail = { goals = spot, steps = field.airy(crew.field, spot) } }
            local out                                       = false
            crew.blaster, crew.blast.pace, crew.blast.fresh = "lead", 1000, 0
            for _ = 1, 12 do
                local direction = legs.run(crew, lead, crew.orders.lead)
                if direction ~= nil then
                    lead.x, lead.y = after(lead, direction)
                end
                crew.now = crew.now + crew.pace
                out      = out or lead.y <= 20
            end
            bench.equal(out, case[2], case[1] .. " more to meet, ended at " .. lead.x .. "," .. lead.y)
        end
    end },
    { "a striker gathering for its blast is hit on its way to a tile that holds more, not when a blow costs more than all it could hold", function()
        for _, case in ipairs({ { 40000, true }, { 1e9, false } }) do
            local crew  = bench.crew(40, 29)
            local lead  = bench.join(crew, "lead", "warrior4", 10, 14)
            local bound = {}
            for y = 1, 27, 2 do
                bench.mob(crew, y, 12, y, { dealt = { lead = 1 }, period = 300 })
                bound[y] = true
            end
            for y = 11, 17 do
                bench.mob(crew, 30 + y, 20, y, { period = 100000, still = crew.now + 100000 })
                bench.mob(crew, 40 + y, 21, y, { period = 100000, still = crew.now + 100000 })
            end
            bench.ready(crew)
            local spot                                      = { 14 * 40 + 38 }
            crew.blast                                      = { spell = "포효검황", held = 2, coming = 0, since = 0, dent = case[1], more = 0, nigh = 0, bound = bound, trail = { goals = spot, steps = field.airy(crew.field, spot) } }
            crew.blaster, crew.blast.pace, crew.blast.fresh = "lead", 1, 0
            for _ = 1, 10 do
                local direction = legs.run(crew, lead, crew.orders.lead)
                if direction ~= nil then
                    crew.taken[lead.y * 40 + lead.x] = nil
                    lead.x, lead.y                   = after(lead, direction)
                    crew.taken[lead.y * 40 + lead.x] = lead
                end
                crew.now = crew.now + crew.pace
            end
            bench.equal(lead.x > 12, case[2], "a blow costs " .. case[1] .. ", ended at " .. lead.x .. "," .. lead.y)
        end
    end },
    { "a striker gathering for a blast that deals the same at any distance heads for open ground and not along the wall", function()
        local crew  = bench.crew(29, 29, { { 1, 13 }, { 1, 15 } })
        local lead  = bench.join(crew, "lead", "warrior4", 0, 14)
        local mend  = bench.join(crew, "mend", "poet4", 9, 14)
        crew.map    = 1330
        local yield = require("crew.yield")
        yield.ground(1330)
        yield.grounds[1330] = {}
        crew.ratios         = { [1330] = 0.1 }
        for _, member in ipairs({ lead, mend }) do
            member.buffs["보호"], member.buffs["무장"] = crew.now + 100000, crew.now + 100000
        end
        lead.ready["극'백호참"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
        lead.spells["혈겁만파"], lead.spells["포효검황"] = true, nil
        lead.spells["진백호령"], mend.spells["파력무참"] = true, true
        crew.scouted = {}
        for index in ipairs(require("crew.field").posts(crew.field)) do
            crew.scouted[index] = crew.now + 1
        end
        for index = 0, 7 do
            bench.mob(crew, index + 1, 1 + index % 2, 17 + index % 3, { damage = 1, hp = 1e8, max_hp = 1e8, period = 100000, dealt = { lead = 1 } })
        end
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.spell, "혈겁만파", "a blast is planned")
        bench.equal(crew.blast.fire, false, "still gathering")
        bench.equal(legs.engage(crew, lead, crew.orders.lead), 2, "goes out through the gap")
    end },
    { "a striker gathering for a blast that fades with distance steps where the mobs can close in, not back to the wall", function()
        local crew  = bench.crew(29, 29)
        local lead  = bench.join(crew, "lead", "warrior4", 3, 14)
        local mend  = bench.join(crew, "mend", "poet4", 9, 14)
        crew.map    = 1330
        local yield = require("crew.yield")
        yield.ground(1330)
        yield.grounds[1330] = {}
        crew.ratios         = { [1330] = 0.1 }
        for _, member in ipairs({ lead, mend }) do
            member.buffs["보호"], member.buffs["무장"] = crew.now + 100000, crew.now + 100000
        end
        lead.ready["극'백호참"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
        lead.spells["혈겁만파"], lead.spells["포효검황"] = nil, true
        lead.spells["진백호령"], mend.spells["파력무참"] = true, true
        crew.scouted = {}
        for index in ipairs(require("crew.field").posts(crew.field)) do
            crew.scouted[index] = crew.now + 1
        end
        for row = 0, 5 do
            for column = 5, 6 do
                bench.mob(crew, 4 * row + 2 * (column - 5) + 1, column, 11 - row, { damage = 1, hp = 1e8, max_hp = 1e8, dealt = { lead = 1 } })
                bench.mob(crew, 4 * row + 2 * (column - 5) + 2, column, 17 + row, { damage = 1, hp = 1e8, max_hp = 1e8, dealt = { lead = 1 } })
            end
        end
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.spell, "포효검황", "a blast is planned")
        bench.equal(crew.blast.fire, false, "still gathering")
        bench.equal(legs.engage(crew, lead, crew.orders.lead) == 4, false, "keeps off the wall")
    end },
    { "the way a blast is gathered along keeps off the walls when the open ground is as short", function()
        local crew  = bench.crew(21, 21)
        local steps = field.airy(crew.field, { 20 * 21 + 10 })
        local x, y  = 0, 0
        local walls = 0
        while x ~= 10 or y ~= 20 do
            local best = nil
            for direction = 1, 4 do
                local tx, ty, key = field.walk(crew.field, x, y, direction)
                if tx ~= nil and (best == nil or steps[key] < best.cost) then
                    best = { x = tx, y = ty, cost = steps[key] }
                end
            end
            x, y  = best.x, best.y
            walls = walls + (x == 0 and 1 or 0)
        end
        bench.equal(walls <= 1, true, "leaves the wall at once, stood by it " .. walls)
        bench.equal(steps[0] > steps[10], true, "a corner is farther than the open edge")
        local wall, open = 10 * 21, 10 * 21 + 10
        local along      = steps[wall] - math.min(steps[wall + 1], steps[wall + 21])
        local across     = steps[open] - steps[open + 21]
        bench.equal(math.abs(along - crew.field.most / crew.field.space[wall]) < 0.001 and math.abs(across - crew.field.most / crew.field.space[open]) < 0.001, true,
            "a step costs as much as its ground is closed")
        bench.equal(along > 1.5 * across, true, "beside a wall " .. along .. " in the open " .. across)
    end },
    { "the way a blast is gathered along goes round the mobs where they stand, is kept while open, and breaks through only when all is shut", function()
        local crew = bench.crew(21, 21)
        local lead = bench.join(crew, "lead", "warrior4", 10, 4)
        local legs = require("crew.legs")
        for id, x in ipairs({ 8, 10, 12 }) do
            bench.mob(crew, id, x, 10, { period = 100000 })
        end
        bench.ready(crew)
        local goals = { 20 * 21 + 10 }
        local blast = { trail = { goals = goals, steps = field.airy(crew.field, goals) } }
        local function touched(steps)
            local x, y, count = lead.x, lead.y, 0
            for _ = 1, 100 do
                local best = nil
                for direction = 1, 4 do
                    local tx, ty, key = field.walk(crew.field, x, y, direction)
                    if tx ~= nil and (best == nil or steps[key] < best.cost) then
                        best = { x = tx, y = ty, cost = steps[key] }
                    end
                end
                x, y = best.x, best.y
                for _, mob in pairs(crew.mobs) do
                    count = math.abs(mob.x - x) + math.abs(mob.y - y) <= 1 and count + 1 or count
                end
                if x == 10 and y == 20 then
                    return count
                end
            end
            return nil
        end
        bench.equal(touched(blast.trail.steps) > 0, true, "the way that knows no mobs runs into them")
        local way = legs.detour(crew, lead, blast)
        bench.equal(touched(way.steps), 0, "the way round passes beside none")
        crew.mobs[2] = nil
        bench.equal(legs.detour(crew, lead, blast) == way, true, "kept while no mob stands in it")
        for id = 1, 21 do
            bench.mob(crew, id, id - 1, 10, { period = 100000 })
        end
        local through = legs.detour(crew, lead, blast)
        bench.equal(through ~= way, true, "chosen anew once shut")
        bench.equal(touched(through.steps) ~= nil, true, "every way shut: straight through")
        bench.equal(legs.detour(crew, lead, { trail = { steps = {} } }).goals, nil, "a trail without goals stays as it is")
    end },
    { "a gathering walk goes on only while it comes nearer its target than it has been", function()
        local blast = { trail = { oid = 1, steps = { [1] = 5, [2] = 4, [3] = 6, [4] = 3 } } }
        bench.equal(legs.nearing(blast, 1, 2), true, "one step nearer")
        bench.equal(legs.nearing(blast, 2, 3), false, "a step away")
        bench.equal(legs.nearing(blast, 3, 1), false, "back over ground it has walked")
        bench.equal(legs.nearing(blast, 1, 4), true, "nearer than ever")
        blast.trail = { oid = 2, steps = { [1] = 9, [2] = 8 } }
        bench.equal(legs.nearing(blast, 1, 2), true, "another target starts anew")
    end },
    { "a striker gathering for a blast that deals more from nearer steps toward the mobs in its reach", function()
        local crew, lead = onward()
        bench.mob(crew, 1, 10, 5, { period = 100000 })
        bench.ready(crew)
        crew.blast = { spell = "포효검황", held = 1, since = 0, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7) }
        bench.equal(herd(crew, lead, 0), 1, "toward the mob")
    end },
    { "a striker gathering for its blast gives up a drawn mob that stopped coming", function()
        local crew, lead = onward()
        local mob        = bench.mob(crew, 1, 19, 10, { dealt = { lead = 1 } })
        bench.ready(crew)
        crew.mobs[1].dealt = { lead = 1 }
        crew.blast         = { spell = "포효검황", held = 0, since = 0, way = field.onto(crew.field, 7), trail = field.onto(crew.field, 7) }
        herd(crew, lead, 0)
        bench.equal(crew.mobs[1].dealt ~= nil, true, "kept while it may still come")
        crew.now = crew.now + 2 * mob.period
        herd(crew, lead, 0)
        bench.equal(crew.mobs[1].dealt, nil, "given up")
    end },
    { "a member the lead sees only across a wall walks round it to join the lead at the door", function()
        local walls = {}
        for y = 0, 29 do
            walls[#walls + 1] = { 12, y }
        end
        local crew  = bench.crew(41, 41, walls, { { 0, 10, false, 7 } })
        local lead  = bench.join(crew, "lead", "warrior4", 6, 10)
        local mend  = bench.join(crew, "mend", "poet4", 17, 12)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        bench.ready(crew)
        bench.equal(crew.advance, true, "advance")
        bench.equal(field.sees(crew.field, lead.x, lead.y, mend.x, mend.y), true, "in sight of the lead")
        local steps = field.flow(crew.field, lead.x, lead.y)
        local start = steps[mend.y * 41 + mend.x]
        for _ = 1, start do
            crew.now = crew.now + crew.pace
            bench.ready(crew)
            local direction = legs.run(crew, mend, crew.orders.mend)
            if direction ~= nil then
                mend.x, mend.y = after(mend, direction)
            end
        end
        bench.equal(mend.x < 12, true, "past the wall")
    end },
    { "a member that landed on the way back steps off it onto the floor before walking on", function()
        local function landed(spots)
            local crew  = bench.crew(21, 21, nil, { { 0, 10, false, 7 }, { 20, 10 } })
            local lead  = bench.join(crew, "lead", "warrior4", spots[1][1], spots[1][2])
            local mend  = bench.join(crew, "mend", "poet4", spots[2][1], spots[2][2])
            local more  = bench.join(crew, "more", "poet4", spots[3][1], spots[3][2])
            crew.onward = { map = 7 }
            crew.route  = function(map)
                return map
            end
            bench.ready(crew)
            return crew, lead, mend, more
        end
        local crew, lead = landed({ { 20, 10 }, { 17, 10 }, { 16, 10 } })
        bench.equal(crew.advance, true, "advance")
        bench.equal(field.onto(crew.field, 7).steps[10 * 21 + 20], nil, "the way back is no floor")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "the lead steps off toward the door")
        local mend
        crew, lead, mend = landed({ { 15, 10 }, { 20, 10 }, { 14, 11 } })
        bench.equal(legs.run(crew, mend, crew.orders.mend), 4, "a healer the lead sees steps off too")
        crew, lead = landed({ { 20, 10 }, { 19, 10 }, { 16, 10 } })
        bench.equal(legs.advance(crew, lead, crew.orders.lead) ~= nil, true, "around a mate on the nearest tile")
        local more
        crew, lead, mend, more = landed({ { 20, 10 }, { 19, 10 }, { 20, 9 } })
        bench.mob(crew, 1, 20, 11, { damage = 100 })
        crew.prey = {}
        state.occupy(crew)
        bench.equal(legs.advance(crew, lead, crew.orders.lead), nil, "held in by two mates and a mob")
        bench.equal(legs.run(crew, mend, crew.orders.mend) ~= nil or legs.run(crew, more, crew.orders.more) ~= nil, true, "a mate walks on and opens a tile")
        crew, lead = landed({ { 20, 10 }, { 17, 10 }, { 16, 10 } })
        bench.mob(crew, 1, 19, 10, { damage = 100 })
        bench.mob(crew, 2, 20, 9, { damage = 100 })
        bench.mob(crew, 3, 20, 11, { damage = 100 })
        crew.prey = {}
        state.occupy(crew)
        bench.equal(legs.advance(crew, lead, crew.orders.lead), nil, "waits while every tile beside is held")
        crew.mobs[2] = nil
        state.occupy(crew)
        bench.equal(legs.advance(crew, lead, crew.orders.lead), 1, "and steps off once one opens")
        crew, lead = landed({ { 20, 10 }, { 17, 10 }, { 16, 10 } })
        bench.mob(crew, 1, 19, 10, { damage = 100 })
        bench.ready(crew)
        bench.equal(crew.advance, false, "a hunted mob beside is fought, not walked past")
        crew, lead = landed({ { 0, 10 }, { 1, 10 }, { 1, 9 } })
        bench.equal(legs.advance(crew, lead, crew.orders.lead), nil, "one standing on the door onward waits to be carried over")
        lead.stood = { x = lead.x, y = lead.y, at = crew.now - 2 * crew.pace }
        bench.equal(legs.advance(crew, lead, crew.orders.lead) ~= nil, true, "one the door never carried over steps off it to walk in again")
    end },
    { "with a floor onward and no mob the crew walks to its door and waits there", function()
        local crew, lead, mend = onward()
        bench.ready(crew)
        bench.equal(crew.advance, true, "advance")
        bench.equal(crew.settled, nil, "settled")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "striker toward the door")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 4, "healer toward the door")
    end },
    { "at the gate a mob is prey only when it stands beside a member, so one in sight does not hold the crew from its door", function()
        local crew, lead = onward()
        crew.gate        = true
        local mob        = bench.mob(crew, 1, 12, 15)
        bench.ready(crew)
        bench.equal(crew.advance, true, "walks on past a mob in sight")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "toward the door")
        mob.x, mob.y = 11, 10
        bench.ready(crew)
        bench.equal(crew.advance, false, "one beside a member is fought first")
    end },
    { "on a gate that is no hunting ground a mob beside a member is no prey and the crew keeps the gate, while on a hunting gate it is fought there", function()
        local online       = require("crew.online")
        local crew, lead   = onward()
        crew.gate          = true
        crew.field.hunting = false
        bench.mob(crew, 1, 12, 11, { hp = 100, max_hp = 100, damage = 10 })
        bench.ready(crew)
        bench.equal(next(crew.prey), nil, "no prey")
        bench.equal(crew.advance, true, "walks on")
        bench.equal(online.yield(crew, lead), nil, "keeps the gate")
        crew.field.hunting = true
        bench.ready(crew)
        bench.equal(crew.prey[1], true, "beside a member on a hunting gate")
        bench.equal(crew.advance, false, "fought first")
        bench.equal(online.yield(crew, lead), nil, "keeps the gate to fight it")
    end },
    { "on a gate that is no hunting ground a mob that bars the only way is cleared when the striker kills it within the window it stands, and waited out otherwise", function()
        local online = require("crew.online")
        local walls  = {}
        for x = 0, 20 do
            walls[#walls + 1] = { x, 9 }
            walls[#walls + 1] = { x, 11 }
        end
        local crew = bench.crew(21, 21, walls, { { 0, 10, false, 7 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10, { swing = 1000 })
        bench.join(crew, "mend", "poet4", 12, 10)
        crew.onward, crew.gate, crew.field.hunting = { map = 7 }, true, false
        crew.route                                 = function(map)
            return map
        end
        local mob                                  = bench.mob(crew, 1, 9, 10, { hp = 100, max_hp = 100, damage = 10 })
        bench.ready(crew)
        bench.equal(crew.prey[1], true, "an easy blocker is prey")
        bench.equal(crew.advance, false, "cleared before walking on")
        bench.equal(online.yield(crew, lead), nil, "keeps the gate to clear it")
        mob.hp, mob.max_hp = 2000000000, 2000000000
        bench.ready(crew)
        bench.equal(next(crew.prey), nil, "a hard blocker is not")
        bench.equal(crew.advance, true, "waited out")
        mob.hp, mob.max_hp, mob.x, mob.y = 100, 100, 8, 10
        bench.ready(crew)
        bench.equal(next(crew.prey), nil, "not beside the striker yet")
        mob.x, mob.y, mob.id = 9, 10, 8
        bench.ready(crew)
        bench.equal(crew.prey[1], true, "a quiet blocker is still cleared on an ordinary way")
        lead.lost = { map = 7, x = 3, y = 3 }
        tactics.prey(crew)
        bench.equal(next(crew.prey), nil, "on the way back to a corpse a quiet blocker is waited out")
        mob.dealt = { lead = 4 }
        tactics.prey(crew)
        bench.equal(crew.prey[1], true, "one already struck is fought")
    end },
    { "at the gate with no mob in sight a member is ready only with the health the first floor's mobs ask of a landing alone", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10, false, 139 } })
        local lead = bench.join(crew, "lead", "warrior4", 1, 10)
        bench.join(crew, "mend", "poet4", 2, 10)
        crew.onward, crew.gate = { map = 139 }, true
        crew.route             = function(map)
            return map
        end
        lead.hp                = 1
        bench.ready(crew)
        bench.equal(crew.advance, true, "walks to the door")
        bench.equal(crew.settled, nil, "but does not go in")
        bench.equal(crew.brace > 0, true, "the landing is weighed by the floor's mobs")
        lead.hp = lead.max_hp
        bench.ready(crew)
        bench.equal(crew.settled ~= nil, true, "goes in once whole")
    end },
    { "at the gate a healer below what the landing deals before its first act waits for it, and is mended only once the striker is whole", function()
        local crew             = bench.crew(21, 21, nil, { { 0, 10, false, 139 } })
        local lead             = bench.join(crew, "lead", "warrior63", 1, 10)
        local mend             = bench.join(crew, "mend", "poet63", 2, 10)
        crew.onward, crew.gate = { map = 139 }, true
        crew.route             = function(map)
            return map
        end
        mend.hp                = 1
        bench.ready(crew)
        bench.equal(mend.foothold > 0, true, "the landing asks a footing of the healer")
        bench.equal(crew.settled, nil, "waits")
        bench.ready(crew)
        bench.equal(mend.due ~= nil and mend.due.hp == mend.foothold + 1, true, "owed its footing")
        lead.hp = 1
        bench.ready(crew)
        bench.ready(crew)
        bench.equal(mend.due == nil or mend.due.hp ~= mend.foothold + 1, true, "not before the striker")
        lead.hp, mend.hp = lead.max_hp, mend.foothold + 1
        bench.ready(crew)
        bench.equal(crew.settled ~= nil, true, "goes in on its footing")
    end },
    { "a striker that follows the lead in is asked only what the landing deals before its first act, not what the lead bears alone", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10, false, 139 } })
        local lead = bench.join(crew, "lead", "warrior63", 1, 10)
        local more = bench.join(crew, "more", "warrior63", 2, 10)
        bench.join(crew, "mend", "poet63", 3, 10)
        bench.join(crew, "tend", "poet63", 4, 10)
        bench.join(crew, "heal", "poet63", 5, 10)
        crew.onward, crew.gate = { map = 139 }, true
        crew.route             = function(map)
            return map
        end
        bench.ready(crew)
        local follower = crew.lead == "lead" and more or lead
        local foot     = crew.members.mend.foothold
        bench.equal(foot < crew.brace, true, "the lead bears the whole crew's walk in")
        follower.hp = crew.brace
        bench.ready(crew)
        bench.equal(crew.settled ~= nil, true, "the follower goes in under the lead's line")
        follower.hp = 1
        bench.ready(crew)
        bench.equal(crew.settled, nil, "but not under its own")
    end },
    { "a healer left behind the lead does not step through below its footing while a heal can lift it", function()
        local crew             = bench.crew(21, 21, nil, { { 0, 10, false, 139 } })
        local lead             = bench.join(crew, "lead", "warrior63", 1, 10)
        local mend             = bench.join(crew, "mend", "poet63", 2, 10)
        crew.onward, crew.gate = { map = 139 }, true
        crew.route             = function(map)
            return map
        end
        lead.elsewhere         = 139
        mend.hp                = 1
        bench.ready(crew)
        bench.equal(crew.advance, true, "bound for the lead's floor")
        bench.equal(legs.advance(crew, mend, crew.orders.mend), nil, "stands to be mended")
        mend.mp = 0
        mend.dry = true
        bench.ready(crew)
        bench.equal(legs.advance(crew, mend, crew.orders.mend) ~= nil, true, "goes when nothing can lift it")
        mend.mp, mend.hp = mend.max_mp, mend.max_hp
        bench.ready(crew)
        bench.equal(legs.advance(crew, mend, crew.orders.mend) ~= nil, true, "goes on its footing")
    end },
    { "at the gate a member short of the mana its charge needs waits for it only while it has a drink to fill it with", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10, false, 139 } })
        bench.join(crew, "lead", "warrior63", 1, 10)
        local mend             = bench.join(crew, "mend", "poet63", 2, 10)
        crew.onward, crew.gate = { map = 139 }, true
        crew.route             = function(map)
            return map
        end
        mend.mp                = 0
        mend.dry               = false
        bench.ready(crew)
        bench.equal(crew.orders.mend.charge ~= nil, true, "the healer charges")
        bench.equal(crew.settled, nil, "waits with a drink")
        mend.dry = true
        bench.ready(crew)
        bench.equal(crew.settled ~= nil, true, "goes in with none")
    end },
    { "a mob in sight keeps the crew on the floor", function()
        local crew = onward()
        bench.mob(crew, 1, 12, 10)
        bench.ready(crew)
        bench.equal(crew.advance, false, "advance")
    end },
    { "on a swept floor only a mob worth its detour to the door keeps the crew, a far one is left", function()
        local crew = onward()
        local tactics = require("crew.tactics")
        for index in ipairs(field.posts(crew.field)) do
            crew.scouted = crew.scouted or {}
            crew.scouted[index] = crew.now
        end
        crew.harm, crew.fought = 1000, 10000
        local far              = bench.mob(crew, 1, 20, 0, { id = 2, hp = 100 })
        crew.since             = crew.now - 1000
        crew.dropped           = tactics.worth(crew, far) / 5 / (1 + crew.exp)
        bench.ready(crew)
        bench.equal(crew.prey ~= nil and crew.prey[1], nil, "far mob hunted")
        bench.equal(crew.advance, true, "marches past the far mob")
        bench.mob(crew, 2, 8, 10, { id = 2, hp = 100 })
        bench.ready(crew)
        bench.equal(crew.prey[2], true, "near mob on the way hunted")
        bench.equal(crew.advance, false, "the near mob holds the crew")
        bench.equal(legs.quarry(crew, crew.members.lead), crew.mobs[2], "the striker goes for the near mob")
    end },
    { "while a member's corpse lies on the floor only the mobs beside a living member or between it and its corpse are hunted", function()
        local crew, lead, mend = onward()
        mend.corpse = { x = 3, y = 10 }
        bench.mob(crew, 1, 11, 10)
        bench.mob(crew, 2, 10, 15)
        bench.mob(crew, 3, 6, 12)
        bench.ready(crew)
        bench.equal(crew.prey[1], true, "the mob beside the striker")
        bench.equal(crew.prey[2], nil, "the mob away")
        bench.equal(crew.prey[3], true, "the mob nearer the corpse than its owner")
        crew.mobs[3] = nil
        bench.equal(legs.quarry(crew, lead), crew.mobs[1], "quarry")
        crew.mobs[1] = nil
        bench.ready(crew)
        bench.equal(legs.quarry(crew, lead), nil, "nothing to chase")
    end },
    { "the march is the group leader's decision on the striker's urge, never what a member sees itself", function()
        local crew = onward()
        crew.self, crew.chief = "mend", "mend"
        bench.mob(crew, 1, 12, 3)
        crew.heard = { lead = { urge = true } }
        bench.ready(crew)
        bench.equal(crew.advance, true, "the leader marches on the striker's urge with a mob in its own sight")
        bench.equal(crew.go, true, "the leader posts the march")
        crew.mobs = {}
        crew.heard = { lead = { urge = false } }
        bench.ready(crew)
        bench.equal(crew.advance, false, "no urge, no march, though the leader sees no mob")
        bench.equal(crew.go, false, "the leader posts the stop")
        crew.self, crew.chief, crew.heard = "more", "mend", {}
        crew.ordered = false
        bench.ready(crew)
        bench.equal(crew.advance, false, "a member waits for the leader")
        bench.mob(crew, 1, 12, 3)
        crew.ordered = true
        bench.ready(crew)
        bench.equal(crew.advance, true, "a member follows the leader's march with a mob in its own sight")
        bench.equal(crew.go, nil, "a member posts no march")
        crew.self, crew.chief, crew.ordered = "lead", "mend", nil
        crew.mobs = {}
        bench.ready(crew)
        bench.equal(crew.urge, true, "the striker urges")
        bench.equal(crew.advance, false, "the striker itself waits for the leader")
    end },
    { "a fallen member keeps the crew on the floor", function()
        local crew, _, mend = onward()
        mend.dead           = true
        bench.ready(crew)
        bench.equal(crew.advance, false, "advance")
    end },
    { "a mate fallen on another floor draws the crew there, one fallen here is raised first", function()
        local crew, lead, mend, more = onward()
        crew.onward = nil
        mend.spells["부활"], more.spells["부활"] = true, true
        more.dead, more.elsewhere, more.mp = true, 7, 0
        bench.ready(crew)
        bench.equal(crew.rising.more, "mend", "raiser")
        bench.equal(crew.advance, true, "advance")
        bench.equal(crew.bound.map, 7, "toward the fallen")
        lead.dead = true
        bench.ready(crew)
        bench.equal(crew.raises.mend, "lead", "the one here first")
        bench.equal(crew.advance, false, "stays for it")
    end },
    { "a living mate on a third floor does not hold the way to the fallen", function()
        local crew, lead, mend, more = onward()
        mend.spells["부활"] = true
        lead.dead, lead.elsewhere = true, 7
        more.elsewhere = 9
        bench.ready(crew)
        bench.equal(crew.advance, true, "advance")
        bench.equal(crew.bound.map, 7, "toward the fallen")
        lead.dead = false
        bench.ready(crew)
        bench.equal(crew.advance, false, "with nobody fallen the crew gathers")
    end },
    { "a raiser short of mana fills it at the door before it goes to the fallen", function()
        local crew, lead, mend, more = onward()
        mend.spells["부활"] = true
        lead.dead, lead.elsewhere = true, 7
        more.elsewhere = 7
        mend.x, mend.mp, mend.dry, mend.stock = 1, 0, false, { ["동동주"] = 1 }
        bench.ready(crew)
        bench.equal(crew.advance, true, "advance")
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "waits for its mana")
        mend.mp = mend.max_mp
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), 4, "steps through")
    end },
    { "a raiser with no way to the fallen does not count, and one on its floor goes before a nearer one elsewhere", function()
        local crew, lead, mend, more = onward()
        mend.spells["부활"], more.spells["부활"] = true, true
        crew.map = 5
        lead.dead, lead.elsewhere = true, 7
        more.elsewhere = 7
        more.x, mend.x = 20, 10
        bench.ready(crew)
        bench.equal(crew.rising.lead, "more", "on the same floor")
        more.elsewhere = 9
        crew.joined    = function()
            return false
        end
        bench.ready(crew)
        bench.equal(crew.rising.lead, nil, "nobody can come")
        bench.equal(crew.advance, false, "no march")
    end },
    { "gathered, the striker steps through at once and the healers go right behind it, never ahead", function()
        local crew, lead, mend, more = onward()
        lead.x, mend.x, more.x       = 1, 2, 3
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "striker through the door at once")
        bench.equal(legs.exits(crew, lead, crew.orders.lead, 4), true, "the step leaves")
        local behind = legs.run(crew, mend, crew.orders.mend)
        bench.equal(behind ~= nil and legs.exits(crew, mend, crew.orders.mend, behind), false, "the healer behind it closes in without leaving first")
        lead.x, mend.x, mend.y = 2, 1, 9
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "a healer nearer the door than the striker waits")
    end },
    { "two members on one tile part toward open ground, never into a dead end beside them", function()
        local crew = bench.crew(21, 21, { { 9, 9 }, { 11, 9 }, { 10, 8 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 10)
        bench.ready(crew)
        local moved = 0
        for _, member in ipairs({ lead, mend }) do
            local side = legs.run(crew, member, crew.orders[member.name])
            if side ~= nil then
                local x, y = after(member, side)
                bench.equal(x == 10 and y == 9, false, member.name .. " stays out of the pocket")
                moved = moved + 1
            end
        end
        bench.equal(moved > 0, true, "one of them steps off")
    end },
    { "a striker whose way to the door is held by a healer that can step aside waits for it to give way, then walks straight on", function()
        local crew, lead, mend, more = onward()
        lead.x, mend.x, more.x       = 4, 3, 2
        bench.ready(crew)
        crew.now = crew.now + crew.beat + 1
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "the striker holds")
        bench.equal(lead.want, 10 * crew.field.width + 3, "and wants the healer's tile")
        local aside = legs.run(crew, mend, crew.orders.mend)
        assert(aside == 1 or aside == 3, "the healer steps aside, got " .. tostring(aside))
        mend.x, mend.y = after(mend, aside)
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "the striker walks on")
    end },
    { "a striker chasing a mob past a healer in its way asks for the healer's tile and the healer gives way, so the two never mirror each other's steps", function()
        local crew = bench.crew(21, 21, { { 11, 3 }, { 12, 3 } })
        local lead = bench.join(crew, "lead", "warrior4", 11, 4)
        local mend = bench.join(crew, "mend", "poet4", 12, 4)
        bench.mob(crew, 7, 18, 5, { damage = 1 })
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "the striker holds")
        bench.equal(lead.want, 4 * crew.field.width + 12, "and wants the healer's tile")
        local aside = legs.run(crew, mend, crew.orders.mend)
        assert(aside ~= nil, "the healer steps off")
        mend.x, mend.y = after(mend, aside)
        bench.ready(crew)
        local step = legs.run(crew, lead, crew.orders.lead)
        bench.equal(step ~= nil and after(lead, step), 12, "the striker walks on east")
    end },
    { "a striker whose way to the door is held by a healer boxed in by mobs walks around it", function()
        local crew = bench.crew(21, 21, { { 3, 9 }, { 3, 11 } }, { { 0, 10, false, 7 }, { 20, 10 } })
        local lead = bench.join(crew, "lead", "warrior4", 4, 10)
        bench.join(crew, "mend", "poet4", 3, 10)
        bench.join(crew, "more", "poet4", 2, 10)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        bench.ready(crew)
        crew.now        = crew.now + crew.beat + 1
        local direction = legs.run(crew, lead, crew.orders.lead)
        bench.equal(lead.want, nil, "no wait on one that cannot move")
        assert(direction ~= 4, "got " .. tostring(direction))
    end },
    { "a hurt member holds the crossing by the next floor's mobs, not by what this floor dealt", function()
        local crew, lead, mend, more = onward(139)
        lead.x, mend.x, more.x       = 1, 2, 3
        lead.struck, crew.tempo      = lead.max_hp, 1
        lead.hp                      = 1
        bench.ready(crew)
        local land = tactics.landing(139)
        local held = tactics.bear(crew, lead, land.damage) * 4 * (crew.pace * 3 // land.period + 1)
        bench.equal(crew.advance, true, "advance")
        bench.equal(crew.brace, held, "a blow on every side for as long as the crew takes to follow")
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "holds under what it must stand alone")
        lead.hp = held + 1
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "goes as soon as it can stand that, full or not")
    end },
    { "a lone boss on the next floor counts once, not on every side", function()
        local plain, boss = tactics.landing(1854), tactics.landing(1855)
        bench.equal(plain.damage, 90, "four cats alike")
        bench.equal(boss.damage, (1350 + 3 * 90) // 4, "the boss and three cats")
    end },
    { "a crew that forgot its fight still knows the health the next floor asks", function()
        local crew, lead, mend = onward(139)
        bench.ready(crew)
        local brace, foothold = crew.brace, mend.foothold
        lead.struck, mend.struck, crew.tempo = nil, nil, nil
        bench.ready(crew)
        assert(brace > 0 and foothold > 0, "asks for health")
        bench.equal(crew.brace, brace, "the striker's")
        bench.equal(mend.foothold, foothold, "the healer's")
    end },
    { "a striker with no healer goes in once whole even when the next floor asks more than it has", function()
        local crew  = bench.crew(21, 21, nil, { { 0, 10, false, 1576 }, { 20, 10 } })
        local lead  = bench.join(crew, "lead", "warrior63", 1, 10)
        crew.onward = { map = 1576 }
        crew.route  = function(map)
            return map
        end
        lead.hp     = lead.max_hp - 1
        bench.ready(crew)
        assert(crew.brace >= lead.max_hp, "the floor asks more")
        bench.equal(crew.settled, nil, "waits while hurt")
        lead.hp = lead.max_hp
        bench.ready(crew)
        bench.equal(crew.settled ~= nil, true, "goes in whole")
    end },
    { "a hurt healer does not hold the crossing", function()
        local crew, lead, mend, more = onward()
        lead.x, mend.x, more.x       = 1, 2, 3
        mend.hp                      = mend.max_hp // 10
        bench.ready(crew)
        crew.now = crew.now + crew.beat + 1
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "striker through the door")
    end },
    { "once the striker is on the next floor the healers go after it, mobs or not", function()
        local crew, lead, mend = onward()
        lead.elsewhere         = 7
        bench.mob(crew, 1, 12, 10)
        bench.ready(crew)
        bench.equal(crew.advance, true, "advance")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 4, "toward the door")
    end },
    { "a striker that landed alone holds until its crew is over", function()
        local crew, lead, mend, more = onward()
        mend.elsewhere, more.elsewhere = 6, 6
        bench.ready(crew)
        bench.equal(crew.advance, false, "advance")
        bench.equal(crew.orders.lead.retreat, false, "retreat")
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "holds")
    end },
    { "a member out of a drink it can pay for takes the whole crew out once nobody is pressed", function()
        local crew, lead, mend = leaving()
        mend.short             = true
        bench.ready(crew)
        bench.equal(crew.leaving, "supply", "leaving")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 2, "striker toward the way out")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 2, "healer toward the way out")
    end },
    { "a lesson it can take now takes a lone member out, never a crew", function()
        local crew, _, mend = leaving()
        mend.study          = "learn:spell:12"
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "a crew stays")
        local alone = bench.crew(21, 21, nil, { { 0, 10, false }, { 20, 10 } })
        local lead  = bench.join(alone, "lead", "warrior4", 10, 10)
        lead.study  = "learn:spell:12"
        bench.ready(alone)
        bench.equal(alone.leaving, "lesson", "alone")
    end },
    { "a mob beside a member holds the crew on the floor however short it is", function()
        local crew, _, mend = leaving()
        mend.short          = true
        bench.mob(crew, 1, 12, 11)
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "leaving")
    end },
    { "a mob in sight that presses nobody does not hold a crew short of a drink", function()
        local crew, _, mend = leaving()
        mend.short          = true
        bench.mob(crew, 1, 3, 3)
        bench.ready(crew)
        bench.equal(crew.leaving, "supply", "leaving")
    end },
    { "a member already out does not keep the others in", function()
        local crew, lead, mend, more = leaving()
        mend.short                   = true
        lead.out, lead.elsewhere     = true, 0
        bench.ready(crew)
        bench.equal(crew.leaving, "supply", "leaving")
        bench.equal(legs.run(crew, more, crew.orders.more), 2, "healer toward the way out")
    end },
    { "the last floor of a lap is left once every post has been seen since the crew came", function()
        local crew = leaving()
        crew.last, crew.entered, crew.scouted = true, crew.now - 1000, {}
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "not searched yet")
        for index in ipairs(field.posts(crew.field)) do
            crew.scouted[index] = crew.now
        end
        bench.ready(crew)
        bench.equal(crew.leaving, "lap", "leaving")
        crew.last, crew.entered = false, crew.now
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "a floor onward")
    end },
    { "a member told by another that the lap is over leaves with it", function()
        local crew, lead, mend = leaving()
        crew.entered           = crew.now - 5000
        lead.told              = { why = "lap", at = crew.now - 1000 }
        bench.ready(crew)
        bench.equal(crew.leaving, "lap", "leaving")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 2, "healer toward the way out")
        crew.entered = crew.now
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "decided before this member came back")
    end },
    { "a floor with no door is not left for service", function()
        local crew = bench.crew(21, 21)
        bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 12, 10, { short = true })
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "leaving")
    end },
    { "the way out goes outside where it can be reached, else to another floor", function()
        local both = bench.open(21, 21, {}, { { 0, 10, false, 7 }, { 20, 10, true, 9 } })
        local way  = field.leave(both)
        bench.equal(way.steps[10 * 21 + 1], 18, "past the floor door toward the outside")
        local lone = bench.open(21, 21, {}, { { 0, 10, false, 7 } })
        table.insert(lone.exits, { x = 5, y = 30, far = 0, dest = 9 })
        way = field.leave(lone)
        bench.equal(way ~= nil, true, "an outside door off the map leaves the floor door")
        bench.equal(way.steps[10 * 21 + 1], 0, "beside the floor door")
        bench.equal(way.doors[10 * 21 + 1] ~= nil, true, "stepping into it")
        local deep = bench.open(21, 21, {}, { { 0, 10, false, 7 } })
        table.insert(deep.exits, { x = 20, y = 10, far = 3, dest = 8 })
        deep.open[10 * 21 + 20] = false
        bench.equal(field.leave(deep).steps[10 * 21 + 18], 17, "past the door that leads deeper")
    end },
    { "a floor with no door is left by a recall every member holds", function()
        local crew = bench.crew(21, 21)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10, { short = true })
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "no way and no recall")
        lead.scrolls = { ["노란비서"] = 1 }
        bench.ready(crew)
        bench.equal(crew.leaving, "supply", "leaving")
        bench.equal(crew.orders.lead.recall.item, "노란비서", "by the scroll")
        local mend = bench.join(crew, "mend", "poet4", 12, 10)
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "a member without one keeps the crew")
        mend.scrolls = { ["노란비서"] = 1 }
        bench.ready(crew)
        bench.equal(crew.leaving, "supply", "every member holds one")
    end },
    { "a striker walks to a leap spot by the steps of the way, never toward it through a wall and back", function()
        local state = require("crew.state")
        local crew  = state.new(field.new(require("sim.grid").load(140)))
        crew.now    = 100000
        crew.margin = 100
        local lead  = bench.join(crew, "lead", "warrior4", 14, 13)
        bench.join(crew, "mend", "poet4", 10, 15)
        bench.mob(crew, 1, 10, 6, { damage = 300 })
        lead.piles = { { oid = 9, x = 14, y = 14, oids = { 9 }, price = 0, own = true } }
        local path = {}
        for _ = 1, 12 do
            bench.ready(crew)
            local step, _, pick = legs.run(crew, lead, crew.orders.lead)
            if pick ~= nil then
                lead.piles = {}
            end
            if step ~= nil then
                lead.x, lead.y = after(lead, step)
            end
            path[#path + 1] = lead.x .. "," .. lead.y
            crew.now        = crew.now + crew.pace
        end
        for at = 4, #path do
            assert(not (path[at] == path[at - 2] and path[at - 1] == path[at - 3] and path[at] ~= path[at - 1]), "back and forth: " .. table.concat(path, " "))
        end
    end },
    { "two members walking through each other's tile at the same beat do not both step aside and back, the one behind gives way", function()
        local state = require("crew.state")
        local grid  = require("sim.grid").load(6344)
        local shut  = {}
        for index = 1, grid.width * grid.height do
            shut[index] = grid.blocked:sub(index, index)
        end
        local exits = {}
        for _, warp in ipairs({ { 1, 29, 6343 }, { 2, 29, 6343 }, { 27, 29, 6345 }, { 28, 29, 6345 } }) do
            shut[warp[2] * grid.width + warp[1] + 1] = "\1"
            exits[#exits + 1]                        = { x = warp[1], y = warp[2], far = 0, dest = warp[3] }
        end
        local crew  = state.new(field.new({ width = grid.width, height = grid.height, blocked = table.concat(shut), collisions = grid.collisions, exits = exits }))
        crew.now    = 100000
        crew.margin = 100
        local lead  = bench.join(crew, "lead", "warrior35", 14, 7)
        local mend  = bench.join(crew, "mend", "poet35", 13, 7)
        crew.onward = { map = 6345 }
        crew.route  = function(map)
            return map
        end
        lead.piles  = { { oid = 9, x = 5, y = 25, oids = { 9 }, price = 100, own = false } }
        local paths = { lead = {}, mend = {} }
        for _ = 1, 12 do
            bench.ready(crew)
            local steps = {}
            for _, name in ipairs({ "lead", "mend" }) do
                steps[name] = legs.run(crew, crew.members[name], crew.orders[name]) or false
            end
            for _, name in ipairs({ "lead", "mend" }) do
                local member = crew.members[name]
                if steps[name] then
                    local tx, ty = after(member, steps[name])
                    local other  = name == "lead" and mend or lead
                    if other.x ~= tx or other.y ~= ty then
                        member.x, member.y = tx, ty
                    end
                end
                paths[name][#paths[name] + 1] = member.x .. "," .. member.y
            end
            crew.now = crew.now + crew.pace
        end
        for name, path in pairs(paths) do
            for at = 4, #path do
                assert(not (path[at] == path[at - 2] and path[at - 1] == path[at - 3] and path[at] ~= path[at - 1]), name .. " back and forth: " .. table.concat(path, " "))
            end
        end
        bench.equal(lead.y > 7, true, "the striker gets past toward its pile")
    end },
    { "a striker boxed in by mobs does not plan a step until a side opens", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 14)
        for oid, side in ipairs({ { 9, 10 }, { 11, 10 }, { 10, 9 }, { 10, 11 } }) do
            bench.mob(crew, oid, side[1], side[2])
        end
        bench.ready(crew)
        lead.want = 1
        local direction, wake = legs.run(crew, lead, crew.orders.lead)
        bench.equal(direction, nil, "direction")
        bench.equal(wake, crew.now + crew.pace, "judged again at the next pace")
        bench.equal(lead.boxed, true, "boxed")
        bench.equal(lead.want, nil, "no tile wanted while boxed")
        bench.equal(lead.engaged, crew.now, "engaged")
        crew.mobs[4] = nil
        bench.ready(crew)
        bench.equal(legs.boxed(crew, lead, crew.orders.lead), false, "a side opened")
        legs.run(crew, lead, crew.orders.lead)
        bench.equal(lead.boxed, nil, "no longer boxed")
    end },
    { "a crewmate, an exit or a pile underfoot never boxes a member in", function()
        local crew = bench.crew(21, 21, nil, { { 10, 11 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 9, 10)
        bench.mob(crew, 1, 11, 10)
        bench.mob(crew, 2, 10, 9)
        bench.ready(crew)
        bench.equal(legs.boxed(crew, lead, crew.orders.lead), false, "crewmate and exit")
        mend.x = 9
        mend.y = 14
        bench.mob(crew, 3, 9, 10)
        bench.ready(crew)
        bench.equal(legs.boxed(crew, lead, crew.orders.lead), false, "exit")
        crew.field.exits = {}
        bench.equal(legs.boxed(crew, lead, crew.orders.lead), true, "mobs and a wall")
        crew.orders.lead.pile = { oid = 7, x = 10, y = 10, oids = { 7 }, price = 100 }
        bench.equal(legs.boxed(crew, lead, crew.orders.lead), false, "pile underfoot")
    end },
    { "a crew with no melee striker weighs the blows due: its lead casts from a tile in sight and steps off a mob beside it only when the blow costs more than the step", function()
        local crew = bench.crew(30, 21)
        local lead = bench.join(crew, "lead", "mage99", 10, 10, { swing = 1 })
        bench.join(crew, "mend", "mage99", 8, 10, { swing = 1 })
        bench.mob(crew, 1, 14, 10, { damage = 100 })
        bench.ready(crew)
        bench.equal(crew.orders.lead.legs, "engage", "the lead takes the attack-tile score")
        bench.equal(crew.pocket, nil, "no pocket")
        local first  = legs.run(crew, lead, crew.orders.lead)
        local fx, fy = lead.x, lead.y
        if first ~= nil then
            fx, fy = after(lead, first)
        end
        bench.equal(math.abs(fx - 14) + math.abs(fy - 10) >= 4, true, "does not close on a mob it already reaches")
        bench.equal(field.sees(crew.field, fx, fy, 14, 10), true, "keeps the mob in sight")
        crew.mobs[1].x = 11
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "a blow it shrugs off beside it: casts on from where it stands")
        crew = bench.crew(30, 21)
        lead = bench.join(crew, "lead", "mage99", 10, 10, { swing = 1 })
        bench.join(crew, "mend", "mage99", 8, 10, { swing = 1 })
        bench.mob(crew, 1, 11, 10, { damage = 100000 })
        bench.ready(crew)
        local direction = legs.run(crew, lead, crew.orders.lead)
        assert(direction ~= nil, "stays beside a mob whose blow fells it")
        local x, y = after(lead, direction)
        assert(math.abs(x - 11) + math.abs(y - 10) > 1, "steps beside the mob")
        crew = bench.crew(30, 21)
        lead = bench.join(crew, "lead", "warrior63", 10, 10)
        bench.join(crew, "mend", "poet63", 8, 10)
        bench.mob(crew, 1, 14, 10, { damage = 100 })
        bench.ready(crew)
        bench.equal(crew.orders.lead.legs, "engage", "a warrior still closes in")
    end },
    { "a caster standing safe walks to a pile worth the walk while no mob can reach it, even on its last hp, and not to one a mob guards", function()
        local function scene(mx, my, still)
            local crew = bench.crew(30, 21)
            local lead = bench.join(crew, "lead", "mage99", 10, 10, { swing = 1 })
            bench.join(crew, "mend", "mage99", 8, 10, { swing = 1 })
            bench.mob(crew, 1, mx, my, { damage = 40000 })
            if still then
                crew.mobs[1].marks = { ["마비"] = crew.now + 20000 }
            end
            lead.piles               = { { oid = 9, x = 10, y = 13, oids = { 9 }, price = 1000, since = crew.now } }
            crew.dropped, crew.since = 1, crew.now - 100000
            bench.ready(crew)
            lead.hp = 100
            bench.ready(crew)
            return legs.run(crew, lead, crew.orders.lead), lead
        end
        local direction, lead = scene(16, 10, true)
        assert(direction ~= nil, "walks")
        local x, y = after(lead, direction)
        bench.equal(math.abs(x - 10) + math.abs(y - 13), 2, "a step nearer the pile")
        direction, lead = scene(10, 14, false)
        if direction ~= nil then
            x, y = after(lead, direction)
            assert(math.abs(x - 10) + math.abs(y - 13) >= 3, "not toward the guarded pile")
        end
        local crew = bench.crew(30, 21)
        local mage = bench.join(crew, "lead", "mage99", 10, 10, { swing = 1 })
        bench.join(crew, "mend", "mage99", 8, 10, { swing = 1 })
        bench.mob(crew, 1, 16, 10, { damage = 400 })
        mage.piles = { { oid = 9, x = 10, y = 15, oids = { 9 }, price = 1, since = crew.now } }
        bench.ready(crew)
        bench.equal(tactics.idle(crew, mage, mage.piles[1]) < 1, true, "a caster loses less than one step of attacks on a walk in sight of a mob")
        crew = bench.crew(30, 21)
        local hand = bench.join(crew, "lead", "warrior63", 10, 10)
        bench.join(crew, "mend", "poet63", 8, 10)
        bench.mob(crew, 1, 11, 10, { damage = 400 })
        hand.piles = { { oid = 9, x = 10, y = 15, oids = { 9 }, price = 1, since = crew.now } }
        bench.ready(crew)
        bench.equal(tactics.idle(crew, hand, hand.piles[1]), 10, "a striker loses the steps there and back to the mob beside it")
    end },
    { "a striker with hp for less than one blow steps away from a mob beside it onto a tile it can stand on for a pace, not toward another mob", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior63", 10, 10)
        bench.join(crew, "mend", "poet63", 12, 5)
        bench.join(crew, "more", "poet63", 8, 5)
        bench.mob(crew, 1, 10, 11, { damage = 1000, period = 881, acted = crew.now - 281, hp = 3000000, max_hp = 3000000 })
        bench.mob(crew, 2, 12, 11, { damage = 1000, period = 881, acted = crew.now - 281, hp = 3000000, max_hp = 3000000 })
        lead.hp = 10
        bench.ready(crew)
        lead.stood      = { x = 10, y = 10, at = crew.now - 500 }
        lead.casting    = crew.now - 20
        lead.swung      = crew.now - 20
        local direction = legs.run(crew, lead, crew.orders.lead)
        assert(direction ~= nil, "steps")
        local x, y = after(lead, direction)
        bench.equal(math.abs(x - 10) + math.abs(y - 11) > 1 and math.abs(x - 12) + math.abs(y - 11) > 1, true, "beside no mob")
    end },
    { "a striker steps off a blow while the health a late strike keeps still fits its body, and stands once that health would spill", function()
        local function plan(hurt)
            local crew = bench.crew(30, 30)
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            bench.join(crew, "mend", "poet4", 10, 5)
            bench.mob(crew, 1, 11, 10, { damage = 1000, period = 750, acted = crew.now - 400, hp = 3000000, max_hp = 3000000 })
            lead.hp = math.floor(lead.max_hp * hurt)
            bench.ready(crew)
            local order   = crew.orders.lead
            local strokes = {}
            for _, stroke in ipairs(require("crew.hands").strokes(crew, lead, order, 1, true, 0)) do
                if stroke.spare > 0 or hurt == 1 and stroke.kind == 2 then
                    strokes[#strokes + 1] = { kind = 2, at = 0, every = crew.pace, worth = crew.pace, spare = stroke.spare }
                    break
                end
            end
            bench.equal(#strokes, 1, "one strike")
            local view = danger.view(crew, lead.name)
            return (select(7, legs.plan(crew, view, lead, function(x, y, fine)
                return 0, 0, math.abs(x - 11) + math.abs(y - 10) == 1 and fine / (crew.horizon * crew.pace) or 0, 0
            end, 1 / crew.horizon, order, nil, { strokes = strokes, toll = 0.025, leave = false, shut = false })))
        end
        bench.equal(plan(0.2), 2, "far from full: steps away and back")
        bench.equal(plan(1), 1, "full: stands")
    end },
    { "the escape plan takes no blow the hp cannot stand, however much the tile is worth", function()
        local function plan(hp)
            local crew = bench.crew(30, 30)
            local lead = bench.join(crew, "lead", "warrior63", 10, 10)
            bench.join(crew, "mend", "poet63", 20, 20)
            bench.mob(crew, 1, 9, 11, { damage = 1000, period = 300, acted = crew.now, hp = 3000000, max_hp = 3000000 })
            lead.hp = hp
            bench.ready(crew)
            local view = danger.view(crew, lead.name)
            local _, blows = legs.plan(crew, view, lead, function(x, y, fine)
                return (x == 9 and y == 10) and fine * crew.brave or 0
            end, 1, crew.orders.lead)
            return blows
        end
        bench.equal(plan(1000000) > 0, true, "a sturdy striker takes the blow for the tile")
        bench.equal(plan(10), 0, "a striker one blow from death takes none")
    end },
    { "of escape ways with the same blows, steps and end the one over a pile is taken, and a pile off those ways changes nothing", function()
        local function plan(piles)
            local crew = bench.crew(30, 30)
            local lead = bench.join(crew, "lead", "warrior63", 10, 10)
            bench.join(crew, "mend", "poet63", 20, 20)
            bench.mob(crew, 1, 3, 3, { damage = 1000, period = 1000, acted = crew.now, hp = 3000000, max_hp = 3000000 })
            bench.ready(crew)
            lead.piles = piles
            local view = danger.view(crew, lead.name)
            local direction, blows, gx, gy = legs.plan(crew, view, lead, function(x, y, fine)
                return (x == 13 and y == 13) and fine * crew.brave or 0
            end, 1, crew.orders.lead)
            local x, y = after(lead, direction)
            return x, y, blows, gx, gy
        end
        local x, y, blows, gx, gy = plan({})
        bench.equal(gx == 13 and gy == 13, true, "end")
        local ox, oy                = x == 11 and 10 or 11, x == 11 and 11 or 10
        local px, py, taken, ex, ey = plan({ { oid = 5, x = ox, y = oy } })
        bench.equal(px == ox and py == oy, true, "over the pile")
        bench.equal(taken == blows and ex == gx and ey == gy, true, "same blows and end")
        px, py, taken, ex, ey = plan({ { oid = 5, x = 9, y = 10 }, { oid = 6, x = 10, y = 9 } })
        bench.equal(px == x and py == y and taken == blows and ex == gx and ey == gy, true, "a pile off the way")
    end },
    { "a striker that cannot stand the worst blow does not step in between mobs for a pile, a striker that can walks round to the side of one mob", function()
        local function step(hp)
            local crew = bench.crew(30, 30)
            local lead = bench.join(crew, "lead", "warrior63", 10, 10)
            bench.join(crew, "mend", "poet63", 13, 10)
            bench.mob(crew, 1, 9, 11, { damage = 1000, period = 1000, acted = crew.now - 600 })
            bench.mob(crew, 2, 10, 12, { damage = 1000, period = 1000, acted = crew.now - 600 })
            lead.hp = hp
            bench.ready(crew)
            crew.orders.lead.pile = { x = 0, y = 12, own = true, oid = 77 }
            lead.stood = { x = 10, y = 10, at = crew.now - 300 }
            lead.swung, lead.casting = crew.now - 300, crew.now - 300
            local direction = legs.run(crew, lead, crew.orders.lead)
            return direction ~= nil and after(lead, direction) or 10, direction ~= nil and select(2, after(lead, direction)) or 10
        end
        local x, y = step(158)
        bench.equal(x == 10 and y == 11, false, "frail: not between the mobs")
        x, y = step(4000)
        bench.equal(x == 10 and y == 9, true, "sound: round to the side of one mob")
    end },
    { "a walk to a pile steps only onto tiles that hold, and gives the beat to the fight when none does", function()
        local function step(hp)
            local crew = bench.crew(30, 30)
            local lead = bench.join(crew, "lead", "warrior63", 10, 10)
            bench.join(crew, "mend", "poet63", 14, 7)
            bench.mob(crew, 1, 11, 11, { damage = 1000, period = 1000, acted = crew.now - 600 })
            lead.hp = hp
            crew.dropped, crew.since = 1000, crew.now - 100000
            lead.piles = { { x = 10, y = 14, own = true, oid = 77, oids = { 77 }, price = 10000 } }
            bench.ready(crew)
            local order     = crew.orders.lead
            local direction = legs.run(crew, lead, order)
            return direction ~= nil and after(lead, direction) or 10, direction ~= nil and select(2, after(lead, direction)) or 10
        end
        local x, y = step(10)
        bench.equal(x == 10 and y == 11, false, "frail: not beside the mob")
        x, y = step(1000000)
        bench.equal(x == 10 and y == 11, true, "sound: on toward the pile")
    end },
    { "a brawling striker that cannot last the blows due chases only onto tiles that hold", function()
        local function step(hp)
            local crew = bench.crew(30, 30)
            local lead = bench.join(crew, "lead", "warrior63", 10, 10)
            bench.join(crew, "mend", "poet63", 10, 7)
            bench.mob(crew, 1, 10, 12, { damage = 1000, period = 1000, acted = crew.now - 700 })
            lead.hp = hp
            bench.ready(crew)
            local order = crew.orders.lead
            order.brawl = true
            lead.engaged = crew.now
            local direction = legs.run(crew, lead, order)
            return direction ~= nil and after(lead, direction) or 10, direction ~= nil and select(2, after(lead, direction)) or 10
        end
        local x, y = step(56)
        bench.equal(x == 10 and y == 11, false, "frail: not beside the mob")
        x, y = step(1000000)
        bench.equal(x == 10 and y == 11, true, "sound: closes in")
    end },
    { "a healed striker that just swung lets the blow due on the tile beside the mob pass before it steps in, and steps in when no blow is due", function()
        local function step(due)
            local crew = bench.crew(30, 30)
            local lead = bench.join(crew, "lead", "warrior4", 10, 10, { swing = 342 })
            bench.join(crew, "mend", "poet4", 10, 7)
            lead.spells = {}
            bench.mob(crew, 1, 10, 12, { damage = 11000, hp = 5000000, max_hp = 5000000, period = 800, acted = crew.now + due - 800, dealt = { lead = 1 } })
            bench.ready(crew)
            lead.engaged = crew.now
            lead.swung   = crew.now + crew.swing
            return legs.run(crew, lead, crew.orders.lead)
        end
        bench.equal(step(200), nil, "a blow about to land: stays off")
        bench.equal(step(700), 3, "time for a swing: steps in")
    end },
    { "a striker with no way out and no blow due does not back deeper in, whether the mob at the mouth dies within the lookahead or not", function()
        local function scene(hp)
            local walls = {}
            for x = 1, 9 do
                walls[#walls + 1] = { x, 9 }
                walls[#walls + 1] = { x, 11 }
            end
            walls[#walls + 1] = { 1, 10 }
            local crew        = bench.crew()
            crew.field        = bench.open(21, 21, walls)
            local lead        = bench.join(crew, "lead", "warrior35", 4, 10, { swing = 300 })
            bench.join(crew, "mend", "poet35", 14, 10)
            bench.mob(crew, 1, 6, 10, { hp = hp, max_hp = hp, damage = 70, period = 1000, acted = crew.now, dealt = { lead = 1 } })
            bench.ready(crew)
            lead.spells = {}
            bench.ready(crew)
            return crew, lead
        end
        local crew, lead = scene(200)
        local step       = legs.run(crew, lead, crew.orders.lead)
        bench.equal(step ~= 4, true, "the mob at the mouth dies within the lookahead: no step deeper")
        crew, lead = scene(1000000)
        step       = legs.run(crew, lead, crew.orders.lead)
        bench.equal(step ~= 4, true, "a mob that will not die in time: no step deeper either")
    end },
    { "a healer behind the lead in a corridor steps back to leave it room, and holds its place in the open", function()
        local field = require("crew.field")
        local function stepped(walls)
            local crew = bench.crew(21, 21, walls)
            bench.join(crew, "lead", "warrior4", 10, 10)
            local mend = bench.join(crew, "mend", "poet4", 8, 10)
            bench.mob(crew, 1, 11, 10)
            bench.ready(crew)
            local step = legs.run(crew, mend, crew.orders.mend)
            return step ~= nil and mend.x + field.DX[step] or mend.x
        end
        local walls = {}
        for x = 0, 20 do
            walls[#walls + 1] = { x, 9 }
            walls[#walls + 1] = { x, 11 }
        end
        bench.equal(stepped(walls), 7, "one step back in the corridor")
        bench.equal(stepped({}) >= 8, true, "no step back in the open")
    end },
    { "a door onward reached only through a warp inside the map is walked to through that warp", function()
        local walls = {}
        for y = 0, 20 do
            walls[#walls + 1] = { 10, y }
        end
        local crew               = bench.crew(21, 21, walls, { { 8, 10, false, 21 }, { 20, 10, false, 7 } })
        crew.field.exits[1].land = { x = 12, y = 10 }
        local lead               = bench.join(crew, "lead", "warrior4", 5, 10)
        bench.join(crew, "mend", "poet4", 4, 10)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        bench.ready(crew)
        bench.equal(crew.advance, true, "advance")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 2, "toward the warp")
        bench.equal(lead.going ~= nil and lead.going.x == 7 and lead.going.y == 10, true, "aims at the tile before the warp")
        lead.x          = 7
        local door, hop = legs.exits(crew, lead, crew.orders.lead, 2)
        bench.equal(door, true, "the warp is stepped on as a door")
        bench.equal(hop, true, "and is no exit of the map")
        bench.equal(field.leave(crew.field) ~= nil and field.leave(crew.field).doors[7 + 10 * 21] ~= nil, true, "leaving also walks through it")
        local mend = crew.members.mend
        mend.x     = 6
        bench.ready(crew)
        bench.ready(crew)
        bench.equal(crew.settled ~= nil, true, "gathered at the warp, far as the door onward is")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 2, "the lead steps on the warp")
    end },
    { "a mate on the only door tile goes over first when the lead behind it can reach no door, and waits for a lead that can", function()
        local function nook(ahead)
            local walls = {}
            for x = 0, 20 do
                walls[#walls + 1] = { x, 9 }
                walls[#walls + 1] = { x, 11 }
            end
            local crew  = bench.crew(21, 21, walls, { { 0, 10, false, 7 } })
            local lead  = bench.join(crew, "lead", "warrior4", ahead and 1 or 2, 10)
            local mend  = bench.join(crew, "mend", "poet4", ahead and 2 or 1, 10)
            crew.onward = { map = 7 }
            crew.route  = function(map)
                return map
            end
            bench.ready(crew)
            bench.ready(crew)
            return crew, lead, mend
        end
        local crew, lead, mend = nook(false)
        bench.equal(crew.settled ~= nil, true, "settled")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 4, "the mate on the door goes over")
        crew, lead, mend = nook(true)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "the lead on the door goes over")
        bench.equal(legs.run(crew, mend, crew.orders.mend) ~= 4, true, "the mate behind it does not go first")
    end },
    { "a crew walking onward that is held by a bot of another crew on its way marks the tile and the door it aims at", function()
        local walls = {}
        for x = 0, 20 do
            walls[#walls + 1] = { x, 9 }
            walls[#walls + 1] = { x, 11 }
        end
        local crew = bench.crew(21, 21, walls, { { 0, 10, false, 7 } })
        local lead = bench.join(crew, "lead", "warrior4", 12, 10)
        bench.join(crew, "mend", "poet4", 13, 10)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        bench.ready(crew)
        crew.taken[11 + 10 * 21] = { x = 11, y = 10 }
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "held")
        bench.equal(lead.jammed ~= nil and lead.jammed.x == 11 and lead.jammed.y == 10, true, "the held tile")
        bench.equal(lead.going ~= nil and lead.going.x == 1 and lead.going.y == 10, true, "the door it aims at")
        crew.taken[11 + 10 * 21] = nil
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "walks once it opens")
        bench.equal(lead.jammed, nil, "no longer held")
    end },
    { "a mate following its lead while hunting that is held by a bot of another crew marks the tile and aims beside the lead", function()
        local walls = {}
        for x = 0, 20 do
            walls[#walls + 1] = { x, 9 }
            walls[#walls + 1] = { x, 11 }
        end
        local crew = bench.crew(21, 21, walls)
        local lead = bench.join(crew, "lead", "warrior4", 3, 10)
        local mend = bench.join(crew, "mend", "poet4", 14, 10)
        bench.ready(crew)
        bench.equal(crew.advance, false, "hunting, not walking onward")
        bench.equal(crew.orders.mend.modes[#crew.orders.mend.modes], "follow", "the mate follows")
        crew.taken[13 + 10 * 21] = { x = 13, y = 10 }
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "held")
        local jam = mend.jammed
        bench.equal(jam ~= nil and jam.x == 13 and jam.gx == lead.x and jam.gy == lead.y and jam.range == 1, true, "the held tile and the lead")
        bench.equal(mend.going, nil, "nothing posted as its way")
        crew.taken[13 + 10 * 21] = nil
        bench.equal(legs.run(crew, mend, crew.orders.mend), 4, "walks once it opens")
        bench.equal(mend.jammed, nil, "no longer held")
        mend.x = 5
        crew.taken[4 + 10 * 21] = { x = 4, y = 10 }
        legs.run(crew, mend, crew.orders.mend)
        bench.equal(mend.jammed, nil, "near the lead it is not held")
    end },
    { "a mate set down on a closed tile that is no exit steps off it toward the door when its lead is already past", function()
        local walls = {}
        for x = 0, 20 do
            walls[#walls + 1] = { x, 9 }
        end
        local crew = bench.crew(21, 21, walls, { { 5, 11, false, 7 } })
        crew.field.open[10 * 21 + 8] = false
        local lead = bench.join(crew, "lead", "warrior4", 15, 15)
        local mend = bench.join(crew, "mend", "poet4", 8, 10)
        bench.ready(crew)
        lead.elsewhere = 7
        local way = field.onto(crew.field, 7)
        local first, wake = legs.depart(crew, mend, way, 1)
        bench.equal(first, nil, "waits a moment first")
        crew.now = wake
        local step = legs.depart(crew, mend, way, 1)
        bench.equal(step == 3 or step == 4, true, "then steps toward the door")
    end },
    { "a melee bot low on mana walks around a wall to the prey its spells already reach", function()
        for _, half in ipairs({ 1, 3, 6 }) do
            for _, mp in ipairs({ 0, 100, 994 }) do
                bench.equal(circle("warrior63", half, function()
                    return mp
                end, { hp = 4769, max_hp = 4769, max_mp = 994, swing = 430 }), 1, string.format("wall %d mana %d", half, mp))
            end
        end
    end },
    { "mana going up and down walks a melee bot the same way as steady mana", function()
        local change     = { hp = 4769, max_hp = 4769, max_mp = 994, swing = 430 }
        local gap, turns = circle("warrior63", 3, function(tick)
            return tick % 2 == 0 and 994 or 0
        end, change)
        local _, steady  = circle("warrior63", 3, function()
            return 994
        end, change)
        bench.equal(gap, 1, "arrives")
        bench.equal(turns, steady, "steps away only as often as with steady mana")
    end },
    { "a caster keeps its place when its spells kill nearly as fast from there", function()
        for _, profile in ipairs({ "mage4", "mage99", "poet63" }) do
            for _, share in ipairs({ 0.1, 1 }) do
                local gap, _, start = circle(profile, 2, function(_, me)
                    return math.floor(me.max_mp * share)
                end, { swing = 100 })
                bench.equal(gap, start, profile .. " stays")
            end
        end
    end },
    { "a caster with a cross spell walks between mobs it can strike together", function()
        bench.equal(settle({ { 14, 9 }, { 15, 10 }, { 14, 11 } }, 100), 3, "beside all three")
        bench.equal(settle({ { 14, 9 }, { 14, 11 } }, 100), 2, "beside both")
    end },
    { "a caster with a cross spell takes the same tile as one without it when there is a single mob", function()
        local beside, spot = settle({ { 15, 10 } }, 100)
        local _, plain     = settle({ { 15, 10 } }, 100, true)
        bench.equal(beside, 0, "keeps off the mob")
        bench.equal(spot, plain, "same tile")
    end },
    { "a caster with a cross spell stays out from between mobs whose blows cost more than the spell gains", function()
        local beside, spot = settle({ { 14, 9 }, { 15, 10 }, { 14, 11 } }, 1000)
        local _, plain     = settle({ { 14, 9 }, { 15, 10 }, { 14, 11 } }, 1000, true)
        bench.equal(beside, 0, "keeps off the mobs")
        bench.equal(spot, plain, "same tile")
    end },
    { "a caster that is not the lead takes the tile between the mobs too, whoever leads", function()
        for _, mate in ipairs({ "mage99", "warrior4" }) do
            local spots = { { 14, 9 }, { 15, 10 }, { 14, 11 } }
            bench.equal(settle(spots, 100, nil, mate) >= 2, true, "beside the mobs with " .. mate)
            bench.equal(settle(spots, 100, true, mate), 0, "off the mobs without a cross spell with " .. mate)
            bench.equal(settle(spots, 1000, nil, mate), 0, "off the mobs whose blows cost more with " .. mate)
        end
    end },
    { "a cross spell counts a mob on its way by when it lands, and only one that comes for the caster", function()
        local function worth(gap, aims, damage)
            local crew = bench.crew(21, 21)
            local me   = bench.join(crew, "me", "mage99", 10, 10)
            bench.join(crew, "more", "warrior4", 7, 13)
            bench.mob(crew, 1, 11, 10, { damage = damage, hp = 60000, max_hp = 60000, aims = "me", dealt = { me = 1 } })
            if gap ~= nil then
                bench.mob(crew, 2, 10, 10 + gap, { damage = damage, hp = 60000, max_hp = 60000, aims = aims, dealt = { [aims] = 1 } })
            end
            bench.ready(crew)
            return legs.needles(crew, me, crew.orders.me)(10 * crew.field.width + 10)
        end
        local beside, near, far = worth(1, "me", 100), worth(2, "me", 100), worth(3, "me", 100)
        bench.equal(worth(nil, nil, 100), 0, "one mob alone")
        bench.equal(beside > near and near > far and far > 0, true, "sooner is worth more " .. beside .. " " .. near .. " " .. far)
        bench.equal(worth(2, "more", 100), 0, "a mob going for another member")
        bench.equal(worth(10, "me", 100), 0, "a mob that lands after the window")
    end },
    { "a striker with its flanks on steps in between the mobs under a heal, and never for blows worth nothing beside its strike", function()
        local function moved(profile, hp, buffed, spots)
            local crew = bench.crew()
            local me   = bench.join(crew, "me", profile, 10, 10, { swing = 300 })
            bench.join(crew, "mend", profile == "warrior4" and "poet4" or "poet35", 8, 10)
            for _, name in ipairs(buffed and { "측면공격", "후면공격" } or {}) do
                me.buffs[name] = crew.now + 600000
            end
            for oid, spot in ipairs(spots) do
                bench.mob(crew, oid, spot[1], spot[2], { hp = hp, max_hp = hp, damage = 70, period = 1000 })
            end
            bench.ready(crew)
            return legs.run(crew, me, crew.orders.me)
        end
        local ring = { { 9, 10 }, { 12, 10 }, { 11, 9 }, { 11, 11 } }
        bench.equal(moved("warrior35", 1500, true, ring), 2, "in among the mobs")
        bench.equal(moved("warrior35", 1500, false, ring) ~= 2, true, "not without the flanks")
        bench.equal(moved("warrior4", 3000000, true, ring), moved("warrior4", 3000000, false, ring), "the flanks change nothing for a strike owner")
    end },
    { "at the gate a mage that leads asks the health of a landing it cannot hold when the floor's mobs do not yield", function()
        local hunting = require("crew.data.hunting")
        local yield   = require("crew.yield")
        local function entry(change)
            local kept = {}
            for _, spawn in ipairs(yield.site(139).mobs) do
                local mob      = hunting.mobs[spawn.id]
                kept[spawn.id] = { mob.resists, mob.spell_resists }
                for key, value in pairs(change) do
                    mob[key] = value
                end
            end
            local crew = bench.crew(21, 21, nil, { { 0, 10, false, 139 } })
            bench.join(crew, "lead", "mage4", 1, 10)
            bench.join(crew, "more", "mage4", 2, 10)
            crew.onward, crew.gate = { map = 139 }, true
            crew.route             = function(map)
                return map
            end
            local done, failure    = pcall(bench.ready, crew)
            for id, was in pairs(kept) do
                hunting.mobs[id].resists, hunting.mobs[id].spell_resists = was[1], was[2]
            end
            assert(done, failure)
            return crew.entry, crew.brace
        end
        local held, whole = entry({})
        local slow        = entry({ spell_resists = { ["만파지독"] = 1 } })
        local half        = entry({ spell_resists = { ["마비"] = 1, ["만파지독"] = 0.5 } })
        bench.equal(held < whole, true, "held at once")
        bench.equal(entry({ spell_resists = { ["마비"] = 1 } }), held, "the area one is enough")
        bench.equal(slow > held and slow <= whole, true, "one by one")
        bench.equal(half, (held + whole) / 2, "held half the time")
        bench.equal(entry({ resists = { PARALYSIS = 1 } }), whole, "nothing holds them")
    end },
}
