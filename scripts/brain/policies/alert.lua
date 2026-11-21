local data    = require("brain.data.combat")
local profile = require("brain.profile")

local M = {}

local ALARMING = {}
for name, attack in pairs(data.attacks) do
    if attack.seeks then
        ALARMING[name] = true
    end
end

-- A crewmate taking a blow in sight decides again during a long action, the same as my own hit: a healer
-- walking 12s behind its warrior kept walking while the warrior died in its sight (WA+PO 세작, 534-546s).
-- Only a blow past what the decision already weighed decides again: past the worst the mobs beside me or beside that
-- crewmate deal within a cast, kept from the last decision. Woken by every point of every bar, a crew of seven decided
-- again for each blow on any of them, and the thread the seven shared was busy nine seconds of ten through the fights
-- (online 20261121-123924); what stays within them comes back at the next decision, at the end of the action.
function M.watch(brain, bot, snap, query)
    local aid     = require("brain.tasks.aid")
    local battle  = require("brain.policies.battle")
    local members = {}
    for _, member in ipairs(require("brain.policies.party").members(snap)) do
        members[member.self.name] = member
    end
    local crew = {}
    for _, name in ipairs(snap.group or {}) do
        crew[name] = aid.floor(snap, query, members[name])
    end
    brain:concern(bot, {
        attacks = ALARMING,
        hp = math.max(0, math.floor(snap.self.hp - battle.burst(snap))),
        crew = crew
    })
end

function M.reason(brain, bot, current, kind)
    local owner   = bot:name()
    local started = profile.start(owner)
    local first   = require("brain.decide").first(brain, bot, current, kind)
    profile.finish(brain, bot, owner, "alarm:" .. tostring(kind), started)
    return first ~= nil and first.task or nil
end

return M
