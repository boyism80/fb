local M = {}

local SAMPLES = 40
local GRID    = { 0, 0.1, 0.3, 1, 3, 10 }
local RULES   = {
    full = { gate = true, mobs = true, hp = true, mp = true, mob = true, crew = true },
    loose = { gate = true, mobs = true, hp = true, crew = true },
}

local current = nil
local books   = {}
local bands   = {}
local held    = {}
local counts  = {}
local samples = {}

local function count(name, amount)
    counts[name] = (counts[name] or 0) + (amount or 1)
end

local function sample(kind, row)
    samples[kind] = samples[kind] or {}
    if #samples[kind] < SAMPLES then
        table.insert(samples[kind], row)
    end
end

function M.begin(snap)
    current = snap
end

local function record(snap, facts, mob, listed, best, ending, safest, idof)
    local entries  = {}
    local ids      = {}
    local cheapest = math.huge
    local strike   = 0
    for index, entry in ipairs(listed) do
        local id    = tostring(entry.kind) .. ":" .. tostring(entry.key)
        ids[index]  = id
        idof[entry] = id
        entries[id] = { key = entry.rank or entry.value, left = entry.plan.ending, p_die = entry.plan.p_die }
        if (entry.mp or 0) > 0 then
            cheapest = math.min(cheapest, entry.mp)
        end
        strike = math.max(strike, entry.damage or 0)
    end
    local sorted = { table.unpack(ids) }
    table.sort(sorted)
    return {
        now = snap.now,
        map = snap.world.map,
        hp = snap.self.hp or 0,
        mp = snap.self.mp or 0,
        left = (mob.hp or 0) * (mob.ratio or 1),
        mobs = require("brain.policies.battle").present(snap),
        keys = table.concat(sorted, ","),
        ids = ids,
        entries = entries,
        best = best ~= nil and idof[best] or nil,
        cheapest = cheapest,
        strike = strike,
        crew = require("brain.policies.party").floors(snap, facts),
        ending = ending,
        safest = safest,
        chain = 0,
    }
end

local function broken(snap, fresh, ref, burst)
    local found = {}
    found.gate  = fresh.keys ~= ref.keys
    found.mobs  = fresh.mobs ~= ref.mobs
    found.hp    = math.abs(fresh.hp - ref.hp) > burst
    found.mp    = math.abs(fresh.mp - ref.mp) > ref.cheapest
    found.mob   = ref.left - fresh.left > ref.strike
    found.crew  = require("brain.policies.party").endangered(snap, ref.crew)
    return found
end

local function choose(listed, ids, near, ahead, longer)
    local best = nil
    local last = nil
    for index, entry in ipairs(listed) do
        if near[ids[index]] then
            if longer(entry, last) then
                last = entry
            end
            if entry.survives and ahead(entry, best) then
                best = entry
            end
        end
    end
    return best or last
end

local function near(ref, band, scale)
    local top   = ref.best ~= nil and ref.entries[ref.best].key or nil
    local found = {}
    local size  = 0
    for id, entry in pairs(ref.entries) do
        local gap = top ~= nil and (top - entry.key) / scale or 0
        if id == ref.best or gap ~= gap or gap <= band then
            found[id] = true
            size      = size + 1
        end
    end
    return found, size
end

local function drift(fresh, ref, scale)
    local anchor = ref.best ~= nil and fresh.entries[ref.best] ~= nil and
        (fresh.entries[ref.best].key - ref.entries[ref.best].key) or 0
    local worst  = 0
    for id, entry in pairs(fresh.entries) do
        local before = ref.entries[id]
        if before ~= nil then
            local moved = math.abs((entry.key - before.key) - anchor) / scale
            if moved == moved and moved < math.huge then
                worst = math.max(worst, moved)
            end
        end
    end
    return worst
end

local function aggregated(listed, ids, chosen, fresh, ref)
    local ending = -math.huge
    local safest = 1
    for index in ipairs(listed) do
        local id    = ids[index]
        local entry = chosen[id] and fresh.entries[id] or ref.entries[id]
        ending      = math.max(ending, entry.left)
        safest      = math.min(safest, entry.p_die)
    end
    return ending, safest
end

function M.battle(snap, facts, mob, reachable, listed, best, ending, safest, worth, burst, ahead, longer)
    if snap ~= current or #listed == 0 then
        return
    end
    local idof  = {}
    local name  = snap.self.name or ""
    local key   = tostring(mob.oid or mob.name) .. "|" .. tostring(reachable ~= false)
    local scale = worth > 0 and worth or 1
    local fresh = record(snap, facts, mob, listed, best, ending, safest, idof)
    count("battle.calls")
    count("battle.entries", #listed)
    for rule, conditions in pairs(RULES) do
        local book  = books[rule] or {}
        books[rule] = book
        book[name]  = book[name] or {}
        local ref   = book[name][key]
        if ref == nil or ref.map ~= fresh.map or ref.now >= fresh.now then
            count(rule .. ".full.first")
            book[name][key] = fresh
        else
            local flags = broken(snap, fresh, ref, burst)
            local cause = nil
            for _, flag in ipairs({ "gate", "mobs", "hp", "mp", "mob", "crew" }) do
                cause = cause or (conditions[flag] and flags[flag] and flag or nil)
            end
            if cause ~= nil then
                count(rule .. ".full." .. cause)
                book[name][key] = fresh
            else
                local band          = bands[rule .. name] or 0
                local chosen, size  = near(ref, band, scale)
                local picked        = choose(listed, fresh.ids, chosen, ahead, longer)
                local guess, lowest = aggregated(listed, fresh.ids, chosen, fresh, ref)
                count(rule .. ".checked")
                count(rule .. ".weighed", size)
                count(rule .. ".listed", #listed)
                if picked == best then
                    count(rule .. ".same")
                else
                    count(rule .. ".differ")
                    sample(rule, {
                        bot = name,
                        t = snap.now,
                        age = fresh.now - ref.now,
                        mob = tostring(mob.name),
                        full = best ~= nil and idof[best] or "-",
                        check = picked ~= nil and idof[picked] or "-",
                        before = ref.best or "-",
                        band = band,
                        hp = fresh.hp - ref.hp,
                        mp = fresh.mp - ref.mp,
                        dealt = ref.left - fresh.left,
                    })
                end
                if guess ~= ending then
                    count(rule .. ".ending_off")
                end
                if lowest ~= safest then
                    count(rule .. ".safest_off")
                end
                local moved      = ref.best ~= nil and fresh.entries[ref.best] ~= nil and
                    math.abs(fresh.entries[ref.best].key - ref.entries[ref.best].key) / scale or 0
                moved            = moved == moved and moved < math.huge and moved or 0
                local wide, many = near(ref, 2 * moved, scale)
                count(rule .. ".moved.weighed", many)
                if choose(listed, fresh.ids, wide, ahead, longer) ~= best then
                    count(rule .. ".moved.differ")
                end
                for _, limit in ipairs(GRID) do
                    local wide, many = near(ref, limit, scale)
                    count(rule .. ".grid." .. limit .. ".weighed", many)
                    if choose(listed, fresh.ids, wide, ahead, longer) ~= best then
                        count(rule .. ".grid." .. limit .. ".differ")
                    end
                end
                ref.chain           = ref.chain + 1
                bands[rule .. name] = math.max(band, drift(fresh, ref, scale))
            end
        end
    end
end

local function signature(name, action)
    return table.concat({ tostring(name), tostring(action.kind), tostring(action.key or action.buff or action.item),
        tostring(action.oid or action.mob) }, "|")
end

function M.hold(snap, facts, name, action, casting)
    if snap ~= current then
        return
    end
    local combat = require("brain.policies.combat")
    local freed  = math.huge
    for _, ms in pairs(snap.buff_left or {}) do
        if ms > 0 then
            freed = math.min(freed, ms)
        end
    end
    local other = casting and combat.backswing(snap) or combat.cooldown(snap)
    freed       = math.min(freed, other > 0 and other or math.huge)
    count("wait.holds")
    local owner = snap.self.name or ""
    if held[owner] == nil then
        held[owner] = {
            now = snap.now,
            map = snap.world.map,
            hp = snap.self.hp or 0,
            mobs = require("brain.policies.battle").present(snap),
            crew = require("brain.policies.party").floors(snap, facts),
            freed = snap.now + freed,
            action = signature(name, action),
        }
    end
end

function M.acted(snap, facts, name, action)
    if snap ~= current then
        return
    end
    count("acts")
    if action.kind == ACTION.MOVE and action.dest ~= nil and action.dest.placed == true then
        local beside = false
        for _, mob in ipairs(snap.world.mobs or {}) do
            beside = beside or (mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1)
        end
        count(beside and "acts.kite" or "acts.placed")
    end
    local owner = snap.self.name or ""
    local kept  = held[owner]
    held[owner] = nil
    if kept == nil then
        return
    end
    count("wait.runs")
    local cause = nil
    if kept.map ~= snap.world.map then
        cause = "map"
    elseif (snap.self.hp or 0) < kept.hp then
        cause = "hp"
    elseif require("brain.policies.battle").present(snap) ~= kept.mobs then
        cause = "mobs"
    elseif kept.freed <= snap.now then
        cause = "freed"
    elseif require("brain.policies.party").endangered(snap, kept.crew) then
        cause = "crew"
    end
    if cause ~= nil then
        count("wait.full." .. cause)
    elseif signature(name, action) == kept.action then
        count("wait.same")
    else
        count("wait.differ")
        sample("wait", {
            bot = owner,
            t = snap.now,
            age = snap.now - kept.now,
            held = kept.action,
            full = signature(name, action)
        })
    end
end

function M.report()
    return { counts = counts, samples = samples }
end

return M
