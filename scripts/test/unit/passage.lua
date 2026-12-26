local bench    = require("test.bench")
local combat   = require("crew.data.combat")
local grid     = require("sim.grid")
local json     = require("sim.world.json")
local passages = require("crew.data.passage")
local runtime  = require("sim.world.runtime")
local trip     = require("crew.trip")

log = log or function()
end

trip.click = function(oid)
    return oid
end

local function tables(name)
    return json.read("../game/json/" .. name .. ".json")
end

local STEPS = { TOP = { 0, -1 }, RIGHT = { 1, 0 }, BOTTOM = { 0, 1 }, LEFT = { -1, 0 } }

local function talk(road, chance)
    local taken, pages = 0, 0
    local env          = runtime.new({
        id2map = function(id)
            return { id = id }
        end
    })
    env.env.math       = setmetatable({
        random = function(low, high)
            return low + math.floor(chance * (high - low + 1))
        end
    }, { __index = math })
    local RESULT       = env.env.DIALOG_RESULT
    local landed       = nil
    local me           = {}
    local function pick(_, _, _, options)
        taken = taken + 1
        assert(road.answers[taken] ~= nil and options[road.answers[taken]] ~= nil, "no answer for window " .. taken)
        return road.answers[taken], RESULT.NEXT
    end
    me.pursuit, me.list, me.menu = pick, pick, pick
    function me:dialog(_, _, buttons)
        pages = pages + 1
        assert(pages < 50, "the talk never ends")
        return buttons.next and RESULT.NEXT or RESULT.QUIT
    end
    function me:map(map)
        landed = map.id
    end
    env.load(string.format("npc/%d.lua", road.npc)).on_click(me, {})
    return landed, taken
end

local function wanderer(maps, refuses)
    local at     = 632
    local told   = {}
    local memory = { servicing = { at = 7 } }
    local brain  = {}
    function brain:npc(_, name)
        return { oid = 5, name = name }
    end
    function brain:sync()
    end
    function brain:recall(_, key)
        return memory[key]
    end
    function brain:remember(_, key, value)
        memory[key] = value
    end
    function brain:talk(_, _, answers)
        told[#told + 1] = answers
        if refuses ~= nil then
            return refuses
        end
        at = maps[#told] or at
        return "DONE"
    end
    local bot = {}
    function bot:name()
        return "walker"
    end
    function bot:map()
        return at
    end
    return brain, bot, told, memory
end

local EVENT = { type = "PASSAGE", map = 632, x = 29, y = 54 }

return {
    { "the noted answers lead through the real script to every map of the list and to no other", function()
        for _, road in ipairs(passages) do
            local seen = {}
            for index = 0, 199 do
                local landed, taken = talk(road, index / 200)
                bench.equal(taken, #road.answers, "answers used by npc " .. road.npc)
                seen[landed or 0] = true
            end
            for _, map in ipairs(road.to) do
                bench.equal(seen[map], true, "never lands on " .. map)
                seen[map] = nil
            end
            bench.equal(next(seen), nil, "lands on a map not listed")
        end
    end },
    { "the one to talk to stands where the list says, with an open tile in front", function()
        local names, texts, spawned = tables("npc"), tables("string"), tables("npc_spawn")
        for _, road in ipairs(passages) do
            bench.equal(texts[names[tostring(road.npc)].name].ko, road.name, "name")
            local front = nil
            for _, entry in ipairs(spawned[tostring(road.map)]) do
                if entry.npc == road.npc then
                    front = { entry.position.x + STEPS[entry.direction][1], entry.position.y + STEPS[entry.direction][2] }
                end
            end
            bench.equal(front ~= nil, true, "stands on " .. road.map)
            local ground = grid.load(road.map)
            bench.equal(ground.blocked:byte(front[2] * ground.width + front[1] + 1), 0, "the tile in front")
            bench.equal(road.cost * combat.walk >= combat.transfer, true, "costs at least the move itself")
        end
    end },
    { "every map it lands on has open arrival tiles from which a door can be walked to", function()
        local maps, warps = tables("map"), tables("warp")
        for _, road in ipairs(passages) do
            for _, map in ipairs(road.to) do
                local ground = grid.load(map)
                local spots  = maps[tostring(map)].teleport
                bench.equal(#spots > 0, true, "an arrival spot on " .. map)
                local doors = {}
                for _, warp in ipairs(warps[tostring(map)]) do
                    doors[warp.before.y * ground.width + warp.before.x] = true
                end
                for _, spot in ipairs(spots) do
                    local start = spot.Params[2] * ground.width + spot.Params[1]
                    bench.equal(spot.Header, "point", "a single tile")
                    bench.equal(ground.blocked:byte(start + 1), 0, "open arrival on " .. map)
                    local open, seen, found = { start }, { [start] = true }, false
                    for _, cell in ipairs(open) do
                        found = found or doors[cell] == true
                        for _, step in pairs(STEPS) do
                            local x, y = cell % ground.width + step[1], cell // ground.width + step[2]
                            local next = y * ground.width + x
                            if x >= 0 and y >= 0 and x < ground.width and y < ground.height and seen[next] == nil and ground.blocked:byte(next + 1) == 0 then
                                seen[next]      = true
                                open[#open + 1] = next
                            end
                        end
                    end
                    bench.equal(found, true, "a door from the arrival on " .. map)
                end
            end
        end
    end },
    { "a talk that moves the walker goes on, one that does not is tried once more and then the road is shut for this servicing", function()
        local detour                   = trip.detour({ passages = true })
        local brain, bot, told, memory = wanderer({ 33012 })
        bench.equal(trip.passage(brain, bot, detour, EVENT), "on", "moved")
        bench.equal(detour.passages, true, "still open")
        bench.equal(table.concat(told[1], ","), "2,1", "the answers of the list")
        bench.equal(memory.shut, nil, "nothing shut")

        brain, bot, told, memory = wanderer({})
        bench.equal(trip.passage(brain, bot, detour, EVENT), "on", "tried again")
        bench.equal(detour.passages, true, "open for the second try")
        bench.equal(trip.shut(brain, bot), false, "not shut yet")
        bench.equal(trip.passage(brain, bot, detour, EVENT), "on", "looks for another way")
        bench.equal(detour.passages, false, "shut on this walk")
        bench.equal(trip.shut(brain, bot), true, "shut for this servicing")
        memory.servicing = { at = 8 }
        bench.equal(trip.shut(brain, bot), false, "open in the next one")
    end },
    { "a landing on a map not listed shuts the road at once, and a move to another server ends the walk as any does", function()
        local detour     = trip.detour({ passages = true })
        local brain, bot = wanderer({ 9 })
        bench.equal(trip.passage(brain, bot, detour, EVENT), "on", "plans anew from there")
        bench.equal(trip.shut(brain, bot), true, "shut")
        brain, bot           = wanderer({}, "TRANSFERRED")
        local verdict, event = trip.passage(brain, bot, trip.detour({ passages = true }), EVENT)
        bench.equal(verdict .. event.type, "stopTRANSFERRED", "left to the reconnect")
        bench.equal(trip.shut(brain, bot), false, "not a failure")
    end },
    { "a walk to a buyer never takes the road", function()
        bench.equal(trip.detour(trip.wary({ passages = true }, true)).passages, false, "selling")
        bench.equal(trip.detour(trip.wary({ passages = true }, false)).passages, true, "else as given")
        bench.equal(trip.detour().passages, false, "shut unless told")
    end },
    { "a bare member takes the road only on the walk to its own corpse", function()
        local danger = { passages = false, reclaims = true, perilous = { 7 } }
        bench.equal(trip.detour(trip.wary(danger, nil, false)).passages, false, "any other walk")
        local detour = trip.detour(trip.wary(danger, nil, true))
        bench.equal(detour.passages, true, "to the corpse")
        bench.equal(detour.perilous[1], 7, "the dangers stay")
        bench.equal(trip.detour(trip.wary({ passages = false, reclaims = false }, nil, true)).passages, false, "with no price of a scroll at the bank")
    end },
}
