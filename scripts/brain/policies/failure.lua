local data = require("brain.data.combat")

local M = {}

local PERMANENT = { DENIED = true, REFUSED = true, FULL = true }

-- What stood in the way for a moment, mobs or crowd, that the next look may find gone.
local PASSING = { BLOCKED = true, OCCUPIED = true, THREATENED = true, STRUCK = true, ATTACKED = true, ALERTED = true }

-- A task that failed waits before it is tried again, the longer the more it failed, on the map it failed on only: what
-- held it there says nothing of another map. A wait for what stood in the way for a moment keeps the cap a blocked walk
-- has (data.rerank). Doubled with no cap and kept across maps, 44 walks a 흉노 interrupted in one fight left a 검황's
-- FIELD waiting 8.8e14 ms, and after its flight it stood in town for good while its poets waited at the entrance
-- (offline profile wppp seed 0, 268-480s, run 20261120-123919; user 11-20: a flight is fine, the crew must meet again).
function M.remaining(snap, task)
    local record = snap.record.failures[task]
    if record == nil or record.level ~= snap.self.level or record.map ~= snap.world.map then
        return 0
    elseif PERMANENT[record.reason] or (task == "LOOT" and record.reason == "LOOP") then
        return nil
    else
        local wait = record.duration * 2 ^ (record.failures - 1)
        return math.max(0, (PASSING[record.reason] and math.min(wait, data.rerank) or wait) - record.age)
    end
end

function M.allowed(snap, task)
    return M.remaining(snap, task) == 0
end

return M
