local engine  = require("crew.engine")
local tactics = require("crew.tactics")

local M = {}

M.kept = {}
M.tree = {
    name = "activity",
    {
        name = "revive",
        when = { dead = true },
        { name = "await", when = { raiser = true } },
        { name = "self", when = { revives = true } },
        { name = "shrine" },
    },
    {
        name = "recover",
        when = { { dropped = true }, { bare = true } },
        { name = "reclaim", when = { dropped = true } },
        { name = "equip", when = { bare = true } },
    },
    {
        name = "tutorial",
        when = { { lesson = "greet" }, { lesson = "scroll" }, { lesson = "enroll" } },
        { name = "greet", when = { lesson = "greet" } },
        { name = "scroll", when = { lesson = "scroll" } },
        { name = "enroll" },
    },
    {
        name = "study",
        when = { { lesson = "learn" }, { lesson = "art" } },
        { name = "learn", when = { lesson = "learn" } },
        { name = "art" },
    },
    {
        name = "hunt",
        when = { ground = true },
        {
            name = "ready",
            when = { { place = "outside" }, { place = "gate", gathered = false } },
            { name = "crew", when = { crew = "seeking" } },
            { name = "service", when = { short = true } },
            { name = "wait", when = { door = true } },
            { name = "muster" },
        },
        {
            name = "field",
            when = { { place = "gate", gathered = true }, { place = "floor" } },
            { name = "fight", when = { { leaving = false, foes = true }, { leaving = false, place = "floor", swept = false, fetching = false } } },
            { name = "march", when = { { leaving = false, foes = false, place = "gate", onward = true }, { leaving = false, foes = false, swept = true, onward = true }, { leaving = false, foes = false, fetching = true } } },
            { name = "leave", when = { leaving = true } },
        },
    },
    { name = "choose" },
}

function M.tell(line)
    log("debug", line)
end

local function settle(name, activity, context)
    local rounds, stable = engine.settle(activity, function(to, from, why)
        M.tell(string.format("[activity] bot=%s %s > %s by %s %s", name, from or "-", to, why, context))
    end)
    local path, leaf = engine.node(activity)
    if rounds > 0 and (stable == false or leaf == false) then
        M.tell(string.format("[activity] bot=%s lost=%s stable=%s %s", name, path, tostring(stable), context))
    end
end

function M.floor(name, crew, me, swept)
    local activity = M.kept[name]
    if activity == nil then
        activity     = engine.activity(M.tree)
        M.kept[name] = activity
    end
    local foes    = crew.advance ~= true and next(crew.prey or crew.mobs) ~= nil
    local set     = engine.fact
    local rising  = (crew.rising or {})[name]
    local changed = set(activity, "dead", me.dead == true)
    changed       = set(activity, "raiser", rising ~= nil and rising ~= name) or changed
    changed       = set(activity, "revives", rising == name) or changed
    changed       = set(activity, "dropped", false) or changed
    changed       = set(activity, "bare", false) or changed
    changed       = set(activity, "ground", true) or changed
    changed       = set(activity, "crew", false) or changed
    changed       = set(activity, "short", me.short == true) or changed
    changed       = set(activity, "place", crew.gate == true and "gate" or "floor") or changed
    changed       = set(activity, "gathered", (crew.absent or 0) == 0) or changed
    changed       = set(activity, "door", crew.gate == true) or changed
    changed       = set(activity, "foes", foes) or changed
    changed       = set(activity, "swept", swept) or changed
    changed       = set(activity, "onward", crew.onward ~= nil) or changed
    changed       = set(activity, "fetching", tactics.fetching(crew)) or changed
    changed       = set(activity, "leaving", crew.leaving ~= nil) or changed
    if changed then
        settle(name, activity, "from=crew")
    end
end

function M.learn(name, lesson)
    local activity = M.kept[name]
    if activity == nil then
        activity     = engine.activity(M.tree)
        M.kept[name] = activity
    end
    if engine.fact(activity, "lesson", lesson) then
        settle(name, activity, "from=lesson")
    end
end

function M.outside(name, facts, context)
    local activity = M.kept[name]
    if activity == nil then
        activity     = engine.activity(M.tree)
        M.kept[name] = activity
    end
    local changed = false
    for _, fact in ipairs({ "dead", "raiser", "revives", "dropped", "bare", "ground", "crew", "short", "place", "gathered", "door", "foes", "swept", "onward", "fetching", "leaving" }) do
        changed = engine.fact(activity, fact, facts[fact] or false) or changed
    end
    if changed then
        settle(name, activity, context)
    end
    return (engine.node(activity))
end

return M
