local bench  = require("test.bench")
local danger = require("crew.danger")
local field  = require("crew.field")
local legs   = require("crew.legs")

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

local function onward()
    local crew  = bench.crew(21, 21, nil, { { 0, 10, false, 7 }, { 20, 10 } })
    local lead  = bench.join(crew, "lead", "warrior4", 10, 10)
    local mend  = bench.join(crew, "mend", "poet4", 12, 10)
    local more  = bench.join(crew, "more", "poet4", 14, 10)
    crew.onward = { map = 7 }
    crew.route  = function(map)
        return map
    end
    return crew, lead, mend, more
end

return {
    { "the mob being chased stays the prey when another one is nearer", function()
        local crew = bench.crew(40, 21)
        local me   = bench.join(crew, "lead", "warrior4", 20, 10)
        local far  = bench.mob(crew, 1, 30, 10)
        local near = bench.mob(crew, 2, 14, 10)
        bench.equal(legs.quarry(crew, me), near, "nearest without a chase")
        me.chase = { oid = far.oid, x = far.x, y = far.y, steps = field.flow(crew.field, far.x, far.y) }
        bench.equal(legs.quarry(crew, me), far, "chase dropped")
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
    { "no mobs: a healer in a corridor closes up for the one stuck behind it", function()
        local walls = {}
        for y = 2, 12 do
            walls[#walls + 1] = { 9, y }
            walls[#walls + 1] = { 11, y }
        end
        local crew = bench.crew(21, 21, walls)
        bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 7)
        local more = bench.join(crew, "more", "poet4", 10, 6)
        bench.ready(crew)
        bench.equal(legs.run(crew, more, crew.orders.more), nil, "the one behind is blocked")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 3, "the one in front steps toward the lead")
        mend.y = 8
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "no closer than one tile apart")
        bench.equal(legs.run(crew, more, crew.orders.more), 3, "the one behind follows")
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
        local stood = nil
        for y = 8, 13 do
            mend.y = y
            bench.ready(crew)
            if stood == nil and legs.run(crew, mend, crew.orders.mend) == nil then
                stood = y
            end
        end
        assert(stood ~= nil, "no spot four columns off where the healer stands with the aura off")
        mend.y = stood
        mend.buffs["파력무참"] = crew.now + 45000
        bench.ready(crew)
        local direction = legs.run(crew, mend, crew.orders.mend)
        assert(direction ~= nil, "stood out of reach with the aura on")
        local tx, ty = require("crew.field").walk(crew.field, mend.x, mend.y, direction)
        assert(math.max(math.abs(tx - 10), math.abs(ty - 10)) < 4, "step did not close on the striker")
    end },
    { "a striker closing on a mob lines up for its pull when that takes fewer steps than walking up", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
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
    { "a striker fighting beside a mob takes one step onto a lane for its pull, and no more than one", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.join(crew, "more", "poet4", 12, 13)
        bench.mob(crew, 1, 10, 9)
        bench.mob(crew, 2, 14, 11)
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 3, "one step onto the far mob's row")
        crew.mobs[2].y = 12
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "two steps off: stays in the fight")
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
    { "no mobs: the striker waits for a healer that cannot move and is out of sight", function()
        local crew = bench.crew(60, 60, { { 39, 40 }, { 41, 40 }, { 40, 39 }, { 40, 41 } })
        local me   = bench.join(crew, "lead", "warrior4", 4, 4)
        local mend = bench.join(crew, "mend", "poet4", 40, 40)
        bench.ready(crew)
        bench.equal(legs.pinned(crew, mend), true, "pinned")
        bench.equal(legs.pinned(crew, me), false, "lead pinned")
        local direction, wake = legs.run(crew, me, crew.orders.lead)
        bench.equal(direction, nil, "direction")
        bench.equal(wake, crew.now + crew.pace, "wake")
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
        bench.mob(crew, 1, 0, 11, { aims = "lead" })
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
        bench.equal(wake, crew.now + 450 - crew.margin, "wake")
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
    { "a healer in reach and in sight with no mobs stays", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "warrior4", 10, 10)
        local me = bench.join(crew, "mend", "poet4", 10, 13)
        bench.ready(crew)
        bench.equal(legs.run(crew, me, crew.orders.mend), nil, "direction")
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
    { "a paralysed healer out of sight holds the striker, and does not step itself", function()
        local crew = bench.crew(60, 60)
        local me   = bench.join(crew, "lead", "warrior4", 50, 50)
        local mend = bench.join(crew, "mend", "poet4", 10, 10)
        bench.ready(crew)
        assert(legs.roam(crew, me) ~= nil, "a free healer must not hold the striker")
        mend.buffs["마비"] = crew.now + 5000
        bench.ready(crew)
        bench.equal(legs.roam(crew, me), nil, "striker step")
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "healer step")
    end },
    { "a healer under the cover that roots its caster holds the striker and does not step until it ends", function()
        local crew = bench.crew(60, 60)
        local me = bench.join(crew, "lead", "warrior4", 50, 50)
        local mend = bench.join(crew, "mend", "poet4", 10, 10)
        mend.buffs["차폐"] = crew.now + 5000
        bench.ready(crew)
        bench.equal(legs.roam(crew, me), nil, "striker step")
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "healer step")
        mend.buffs["차폐"] = crew.now
        bench.ready(crew)
        assert(legs.roam(crew, me) ~= nil, "the cover ended")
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
    { "a striker gathering for its blast that cannot hold its tile gives way toward the door onward", function()
        local crew, lead = onward()
        bench.mob(crew, 1, 10, 9, { aims = "lead", acted = crew.now - 745 })
        bench.ready(crew)
        crew.blast = nil
        local away = legs.run(crew, lead, crew.orders.lead)
        crew.blast = { spell = "포효검황", held = 1, since = 0 }
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "toward the door")
        bench.equal(away ~= 4, true, "not that way without the plan")
    end },
    { "a striker gathering for its blast waits for a drawn mob at the edge of its sight, and gives it up once it stops coming", function()
        local crew, lead = onward()
        local mob        = bench.mob(crew, 1, 18, 10, { aims = "lead" })
        bench.ready(crew)
        crew.dealt[1] = { lead = 1 }
        crew.blast    = { spell = "포효검황", held = 0, since = 0, way = require("crew.field").onto(crew.field, 7) }
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "waits")
        mob.x = 17
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "walks on once it is inside")
        mob.x    = 19
        crew.now = crew.now + mob.period
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "waits for one out of sight")
        crew.now = crew.now + 2 * mob.period
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "walks on")
        bench.equal(crew.dealt[1], nil, "given up")
    end },
    { "with a floor onward and no mob the crew walks to its door and waits there", function()
        local crew, lead, mend = onward()
        bench.ready(crew)
        bench.equal(crew.advance, true, "advance")
        bench.equal(crew.settled, nil, "settled")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "striker toward the door")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 4, "healer toward the door")
    end },
    { "a mob in sight keeps the crew on the floor", function()
        local crew = onward()
        bench.mob(crew, 1, 12, 10)
        bench.ready(crew)
        bench.equal(crew.advance, false, "advance")
    end },
    { "a fallen member keeps the crew on the floor", function()
        local crew, _, mend = onward()
        mend.dead           = true
        bench.ready(crew)
        bench.equal(crew.advance, false, "advance")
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
    { "a striker whose way to the door is held by a healer walks around it", function()
        local crew, lead, mend, more = onward()
        lead.x, mend.x, more.x       = 4, 3, 2
        bench.ready(crew)
        crew.now        = crew.now + crew.beat + 1
        local direction = legs.run(crew, lead, crew.orders.lead)
        assert(direction == 1 or direction == 3, "got " .. tostring(direction))
    end },
    { "a hurt member holds the crossing", function()
        local crew, lead, mend, more = onward()
        lead.x, mend.x, more.x       = 1, 2, 3
        lead.hp                      = lead.max_hp // 2
        lead.struck, crew.tempo      = lead.max_hp // 8, 750
        bench.ready(crew)
        bench.equal(crew.advance, true, "advance")
        bench.equal(crew.brace, lead.struck * 4 * 2, "a blow on every side for as long as the crew takes to follow")
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "holds under what it must stand alone")
        lead.struck = lead.max_hp // 32
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "goes as soon as it can stand that, full or not")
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
        crew.last = false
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
}
