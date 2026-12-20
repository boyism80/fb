package.path = "../../scripts/?.lua;" .. package.path

local clock   = hrtime or os.clock
local filter  = arg[1]
local detail  = arg[2] == "-v"
local repeats = arg[2] == "-n" and tonumber(arg[3]) or nil

local function files(folder)
    local found = {}
    local pipe  = io.popen([[dir /b "..\..\scripts\test\]] .. folder .. [[\*.lua" 2>nul]])
    for line in pipe:lines() do
        table.insert(found, (line:gsub("%.lua$", "")))
    end
    pipe:close()
    table.sort(found)
    return found
end

local function dig(report, path)
    local value = report.bots
    local first = true
    for part in path:gmatch("[^.]+") do
        if first and value[part] == nil then
            value = report
        end
        first = false
        value = type(value) == "table" and value[part] or nil
        if value == nil then
            return 0
        end
    end
    return value
end

local COMPARE = {
    ["<="] = function(a, b) return a <= b end,
    [">="] = function(a, b) return a >= b end,
    ["=="] = function(a, b) return a == b end,
}

local failed, total = 0, 0
local goals, missed = 0, 0
local began         = clock()

for _, name in ipairs(files("unit")) do
    if filter == nil or name:find(filter, 1, true) then
        for _, case in ipairs(require("test.unit." .. name)) do
            total         = total + 1
            local ok, why = pcall(case[2])
            if ok == false then
                failed = failed + 1
                print(string.format("FAIL unit %s: %s\n     %s", name, case[1], tostring(why)))
            end
        end
    end
end

local stage = require("sim.stage")

local function brief(report)
    local parts = {}
    for name, bot in pairs(report.bots) do
        local casts = {}
        for spell, record in pairs(bot.casts) do
            table.insert(casts, string.format("%s %d", spell, record.landed))
        end
        table.sort(casts)
        table.insert(parts, string.format("%s[hit %d steps %d swings %d %s%s]", name, bot.attacked, bot.steps, bot.swings, table.concat(casts, " "),
            bot.dead and " DEAD" or ""))
    end
    table.sort(parts)
    return table.concat(parts, " ")
end

local function play(file, scene)
    local label              = scene.label ~= nil and (file .. ":" .. scene.label) or file
    local seeds              = detail and 1 or (scene.seeds or 1)
    local first              = (detail and tonumber(arg[3])) or scene.seed or 1
    local sums               = {}
    local kills, load, spent = 0, 0, 0
    local report
    for index = 0, seeds - 1 do
        scene.seed  = first + index
        scene.trace = detail
        local start = clock()
        report      = stage.new(scene):run()
        spent       = spent + clock() - start
        kills, load = kills + report.kills, load + report.load
        for at, rule in ipairs(scene.expect or {}) do
            local value = dig(report, rule[1])
            sums[at]    = (sums[at] or 0) + (value == true and 1 or value == false and 0 or value)
        end
    end
    scene.seed   = first
    local lines  = {}
    local passed = true
    for at, rule in ipairs(scene.expect or {}) do
        local value = sums[at] / seeds
        local ok    = COMPARE[rule[2]](value, rule[3])
        local goal  = rule[4] == "goal"
        if goal then
            goals  = goals + 1
            missed = missed + (ok and 0 or 1)
        else
            total = total + 1
            if ok == false then
                failed, passed = failed + 1, false
            end
        end
        if ok == false or detail then
            table.insert(lines, string.format("  %s %-34s %s %s (got %.4g)", ok and "ok  " or goal and "goal" or "FAIL", rule[1], rule[2], tostring(rule[3]), value))
        end
    end
    print(string.format("%s %-18s %3.0fs x%-2d in %5.2fs  kills %5.2f  load %.2fms/bot-s  %s", passed and "PASS" or "FAIL", label, scene.span, seeds,
        spent, kills / seeds, load / seeds, seeds == 1 and brief(report) or ""))
    if #lines > 0 then
        print(table.concat(lines, string.char(10)))
    end
    if detail then
        for _, line in ipairs(report.log) do
            print(line)
        end
    end
end

function sweep(file, scene)
    local sums, order = {}, {}
    local function add(key, value)
        if sums[key] == nil then
            sums[key] = 0
            table.insert(order, key)
        end
        sums[key] = sums[key] + value
    end
    local start = clock()
    for seed = 1, repeats do
        scene.seed   = seed
        local report = stage.new(scene):run()
        add("kills", report.kills)
        local names = {}
        for name in pairs(report.bots) do
            table.insert(names, name)
        end
        table.sort(names)
        for _, name in ipairs(names) do
            local bot = report.bots[name]
            add(name .. ".hit", bot.attacked)
            add(name .. ".swings", bot.swings)
            add(name .. ".steps", bot.steps)
            add(name .. ".dead", bot.dead and 1 or 0)
            add(name .. ".alive_s", (bot.died or scene.span * 1000) / 1000)
            add(name .. ".falls", bot.falls)
            add(name .. ".crossed", bot.crossed)
            add(name .. ".out", bot.out)
            add(name .. ".crossed_s", (bot.crossed_at or scene.span * 1000) / 1000)
            if bot.fate ~= nil then
                print(string.format("  seed %d %s died %.1fs falls %d %s", seed, name, (bot.died or 0) / 1000, bot.falls, bot.fate))
            end
            for spell, record in pairs(bot.casts) do
                add(name .. ".casts." .. spell, record.landed)
            end
        end
        for part, spent in pairs(report.cost) do
            add("cost." .. part, spent.mean * spent.count)
            add("count." .. part, spent.count)
        end
        add("load_ms_per_bot_s", report.load)
    end
    local parts = {}
    for _, key in ipairs(order) do
        table.insert(parts, string.format("%s %.2f", key, sums[key] / repeats))
    end
    print(string.format("MEAN %s:%s x%d (%.1fs)  %s", file, scene.label or "", repeats, clock() - start, table.concat(parts, "  ")))
end

for _, name in ipairs(files("scene")) do
    local file, label = name, nil
    if filter ~= nil and filter:find(":", 1, true) then
        file, label = filter:match("^(.-):(.*)$")
    end
    if filter == nil or name:find(label ~= nil and file or filter, 1, true) then
        local scene = require("test.scene." .. name)
        if scene[1] == nil then
            scene = { scene }
        end
        for _, one in ipairs(scene) do
            if label == nil or one.label == label then
                if repeats ~= nil then
                    sweep(name, one)
                else
                    play(name, one)
                end
            end
        end
    end
end

print(string.format("%s  %d checks, %d failed, %d of %d goals missed, %.2fs", failed == 0 and "PASS" or "FAIL", total, failed, missed, goals, clock() - began))
return failed == 0 and 0 or 1
