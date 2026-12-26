local combat   = require("crew.data.combat")
local magic    = require("crew.data.spells")
local hunting  = require("crew.data.hunting")
local supplies = require("crew.data.items")
local field    = require("crew.field")
local rain     = require("crew.rain")
local state    = require("crew.state")
local tactics  = require("crew.tactics")

local M = {}

local curable = {}
for _, spell in pairs(magic.spells) do
    for _, name in ipairs(spell.cures or {}) do
        local ill = magic.spells[name]
        if ill ~= nil and (ill.stats ~= nil or ill.dot ~= nil or ill.paralysis == true or ill.blind == true) then
            curable[name] = spell.cures
        end
    end
end

function M.recast(crew, member, name)
    local rate = 0
    for _, mob in pairs(crew.mobs) do
        local kind = hunting.mobs[mob.id] or {}
        for _, hex in ipairs(kind.hexes or {}) do
            if hex.spell == name and (mob.still or 0) <= crew.now and tactics.within(crew, mob, hex, member.x, member.y) then
                rate = rate + tactics.portion(hex, function() return tactics.aimed(crew, mob, member) end) / rain.interval(hex, kind.speed)
            end
        end
    end
    return rate > 0 and 1 / rate or math.huge
end

local function hits(crew, member)
    local rates = {}
    for _, mob in pairs(crew.mobs) do
        if (mob.still or 0) <= crew.now and (mob.damage or 0) > 0 then
            rates[#rates + 1] = tactics.aimed(crew, mob, member) / mob.period
        end
    end
    table.sort(rates, function(a, b) return a > b end)
    local sum = 0
    for index = 1, math.min(#rates, #field.DX) do
        sum = sum + rates[index]
    end
    return sum
end

local function mending(crew)
    local best = 0
    for _, name in ipairs(crew.menders) do
        best = math.max(best, tactics.amount(crew.orders[name].steady.hp, crew.members[name]) / crew.beat)
    end
    return best
end

function M.worth(crew, member, name, left)
    local spell = magic.spells[name]
    local brunt = crew.brunt or 0
    local rate  = hits(crew, member)
    local worse = (spell.stats or {}).buff_defense or 0
    local lost  = 0
    local idle  = 0
    if worse > 0 then
        local flow = (rate * brunt + (member.storm ~= nil and member.storm.raw or 0)) * 1000000
        lost       = left * (tactics.bear(crew, member, flow) - tactics.bear(crew, member, flow, -worse)) / 1000000
    elseif spell.dot ~= nil then
        lost = tactics.ache(crew, member, spell) * left / combat.buff_tick
    elseif spell.paralysis == true then
        local bent  = crew.bents[member.name] or { melee = 0 }
        local power = crew.powers[member.name] or { total = 0 }
        local total = 0
        for _, other in pairs(crew.powers) do
            total = total + other.total
        end
        lost = left * rate * tactics.bear(crew, member, brunt) * (1 - bent.melee)
        idle = (member.pressed or 0) == 0 and total > 0 and left * bent.melee * power.total / total or 0
    end
    local pace = mending(crew)
    return idle + (pace > 0 and lost / pace or lost)
end

local function cost(crew, me, order, cure)
    local fuel = me.mp
    if order.charge ~= nil then
        fuel = me.max_mp * order.charge.chance
    elseif order.drink ~= nil and ((me.stock or {})[order.drink] or 0) > 0 then
        fuel = supplies[order.drink].mp
    end
    return crew.beat * (1 + cure.mp / math.max(fuel, 1))
end

function M.ease(crew, name, ill, ends)
    local member  = crew.members[name]
    member.easing = member.easing or {}
    for _, lifted in ipairs(curable[ill] or {}) do
        member.easing[lifted] = math.max(member.easing[lifted] or 0, ends)
    end
end

function M.news(me)
    local parts = {}
    for ill in pairs(me.buffs) do
        if curable[ill] then
            parts[#parts + 1] = ill
        end
    end
    table.sort(parts)
    if me.eased ~= nil then
        parts[#parts + 1] = string.format("%s:%s:%.0f", me.eased.name, me.eased.ill, me.eased.ends)
    end
    return table.concat(parts, ",")
end

function M.jobs(crew)
    local jobs = {}
    for name, member in pairs(crew.members) do
        local since   = member.ailing or {}
        local lifted  = {}
        member.ailing = {}
        for ill, ends in pairs(state.present(member) and member.buffs or {}) do
            if curable[ill] and ends > crew.now then
                member.ailing[ill] = since[ill] or crew.now
                if ((member.easing or {})[ill] or 0) <= crew.now then
                    local left = math.min(ends - crew.now, M.recast(crew, member, ill))
                    local job  = lifted[curable[ill]]
                    if job == nil then
                        job                  = { name = name, ill = ill, since = member.ailing[ill], left = 0, worth = 0 }
                        lifted[curable[ill]] = job
                        jobs[#jobs + 1]      = job
                    end
                    job.ill   = ill < job.ill and ill or job.ill
                    job.since = math.min(job.since, member.ailing[ill])
                    job.left  = math.max(job.left, left)
                    job.worth = job.worth + M.worth(crew, member, ill, left)
                end
            end
        end
    end
    table.sort(jobs, function(a, b)
        if a.worth ~= b.worth then
            return a.worth > b.worth
        end
        return a.name < b.name or (a.name == b.name and a.ill < b.ill)
    end)
    return jobs
end

local function curers(crew, job, busy)
    local free, frail = {}, {}
    local member      = crew.members[job.name]
    for _, name in ipairs(crew.roster) do
        local other, order = crew.members[name], crew.orders[name]
        local cure         = (order.cures or {})[job.ill]
        if cure ~= nil and busy[name] == nil and state.present(other) and other.mp >= cure.mp and other.pouring ~= true and
            (other == member or field.sees(crew.field, other.x, other.y, member.x, member.y)) and job.left > cost(crew, other, order, cure) then
            local list      = tactics.dying(crew, other) and frail or free
            list[#list + 1] = name
        end
    end
    return table.move(frail, 1, #frail, #free + 1, free)
end

function M.turn(crew, me)
    local busy = {}
    for _, job in ipairs(M.jobs(crew)) do
        local able = curers(crew, job, busy)
        if #able > 0 then
            local pick = able[(crew.now - job.since) // (crew.pace * crew.horizon) % #able + 1]
            busy[pick] = true
            if pick == me.name then
                return job
            end
        end
    end
    return nil
end

function M.outlasts(crew, me, order, job)
    local steady = order.steady
    if steady == nil or me.mp < steady.mp then
        return true
    end
    local target = crew.members[job.name]
    for name, other in pairs(crew.members) do
        if state.present(other) and other.hp < other.max_hp and tactics.dying(crew, other) and
            (other == me or field.sees(crew.field, me.x, me.y, other.x, other.y)) then
            local plan  = crew.orders[name]
            local after = {}
            for _, flow in ipairs(tactics.relief(crew, other)) do
                after[#after + 1] = { at = flow.by == me.name and flow.at + crew.beat or flow.at, every = flow.every, hp = flow.hp, left = flow.left, by = flow.by }
            end
            local healed = tactics.lasts(crew, other, plan, other.hp + tactics.amount(steady.hp, me), other.facing, after)
            local worn   = other.buffs
            if other == target then
                other.buffs = {}
                for ill, ends in pairs(worn) do
                    other.buffs[ill] = ends
                end
                for _, ill in ipairs(curable[job.ill]) do
                    other.buffs[ill] = nil
                end
                plan = setmetatable({ blow = tactics.bear(crew, other, crew.brunt or 0) }, { __index = plan })
            end
            local cured = tactics.lasts(crew, other, plan, other.hp, other.facing, after)
            other.buffs = worn
            if healed > cured then
                return false
            end
        end
    end
    return true
end

local function arms(crew, me, order)
    if crew.firing ~= true then
        return false
    end
    local laid = order.aura ~= nil and (me.buffs[order.aura.spell] or 0) > crew.now
    return crew.blaster == me.name or (crew.firer == me.name and laid == false and (crew.aided or 0) < crew.beat)
end

function M.cure(crew, me, order)
    if order.cures == nil or arms(crew, me, order) then
        return nil
    end
    local job = M.turn(crew, me)
    if job == nil or M.outlasts(crew, me, order, job) == false then
        return nil
    end
    local ends = crew.now + 2 * crew.beat
    M.ease(crew, job.name, job.ill, ends)
    me.eased = { name = job.name, ill = job.ill, ends = ends }
    return { kind = "cast", spell = order.cures[job.ill].spell, target = job.name }
end

return M
