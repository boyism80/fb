local code, scenery, mode = arg[1], arg[2], arg[3]

package.path = code .. "/?.lua;" .. package.path

local json = require("sim.world.json")

local MARK = "@job "

local function scenes(name)
    local made = assert(loadfile(scenery .. "/test/scene/" .. name .. ".lua"))()
    return made[1] == nil and { made } or made
end

local modes = {}

function modes.list(...)
    local listed = {}
    for _, name in ipairs({ ... }) do
        for index, scene in ipairs(scenes(name)) do
            table.insert(listed, {
                file = name,
                index = index,
                label = scene.label or "",
                map = scene.map,
                span = scene.span,
                crew = #scene.crew,
                seed = scene.seed or 1,
                seeds = scene.seeds or 1,
                expect = scene.expect or {},
            })
        end
    end
    return listed
end

function modes.unit(name)
    local result = { total = 0, failures = {} }
    for _, case in ipairs(require("test.unit." .. name)) do
        result.total  = result.total + 1
        local ok, why = pcall(case[2])
        if ok == false then
            table.insert(result.failures, { case[1], tostring(why) })
        end
    end
    return result
end

function modes.scene(name, index, seed)
    local scene  = scenes(name)[tonumber(index)]
    scene.seed   = tonumber(seed)
    local report = require("sim.stage").new(scene):run()
    report.log   = nil
    return report
end

print(MARK .. json.encode(modes[mode](table.unpack(arg, 4))))
return 0
