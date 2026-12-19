package.path = "../../scripts/?.lua;" .. package.path
local stage  = require("sim.stage")
local names  = {}
local function named(file, line)
    local key = file .. ":" .. line
    if names[key] == nil then
        local at, found = 0, nil
        local handle = io.open(file, "r")
        if handle ~= nil then
            for text in handle:lines() do
                at = at + 1
                if at == tonumber(line) then
                    found = text:match("function%s+([%w_%.:]+)") or text:match("local%s+([%w_]+)%s*=%s*function") or text:match("([%w_%.]+)%s*=%s*function")
                    break
                end
            end
            handle:close()
        end
        local short = file:match("([%w_]+)%.lua$") or file
        names[key] = short .. "." .. (found or ("<" .. line .. ">"))
    end
    return names[key]
end
local scenes = require("test.scene." .. arg[1])
local picked = nil
for _, scene in ipairs(scenes) do
    if scene.label == arg[2] then picked = scene end
end
local rounds = tonumber(arg[3]) or 3
local began  = hrtime()
sampling(1)
for seed = 1, rounds do
    picked.seed = seed
    stage.new(picked):run()
end
local stacks = sampled()
local wall   = hrtime() - began
local total, self, whole, lines = 0, {}, {}, {}
for stack, count in pairs(stacks) do
    total = total + count
    local seen, first = {}, true
    for frame in stack:gmatch("[^;]+") do
        local file, line, at = frame:match("^(.*):(%-?%d+)@?(%-?%d*)$")
        local name = file == "[C]" and "[C]" or named(file, line)
        if first then
            self[name] = (self[name] or 0) + count
            if at ~= "" then
                local key = name .. ":" .. at
                lines[key] = (lines[key] or 0) + count
            end
            first = false
        end
        if seen[name] == nil then
            seen[name]  = true
            whole[name] = (whole[name] or 0) + count
        end
    end
end
local function top(title, found, limit)
    local rows = {}
    for name, count in pairs(found) do rows[#rows + 1] = { name, count } end
    table.sort(rows, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
    print(title)
    for index = 1, math.min(limit, #rows) do
        print(string.format("  %5.1f%%  %-40s %d", rows[index][2] * 100 / total, rows[index][1], rows[index][2]))
    end
end
print(string.format("%s:%s rounds=%d wall=%.2fs samples=%d", arg[1], arg[2], rounds, wall, total))
top("self", self, tonumber(arg[4]) or 22)
top("inclusive", whole, tonumber(arg[4]) or 22)
top("lines", lines, 14)
