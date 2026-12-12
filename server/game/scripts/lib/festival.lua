local event = require('lib.event')

local M = {}

function M.is(name)
    return event.is(name)
end

-- Lunar calendar year for annual festival quest resets.
function M.lunar_year()
    local lunar = to_lunar(datetime())
    if lunar == nil then
        return 0
    end
    return lunar.year or 0
end

-- If the quest was completed (or stamped) in a previous lunar year, clear it for replay.
-- Param convention: leading number is lunar year (e.g. "2026" or "2026:0:0:0").
function M.reset(q)
    if q == nil then
        return M.lunar_year()
    end

    local year = M.lunar_year()
    local p = q:param() or ''
    local stored = tonumber(string.match(p, '^(%d+)'))

    if q:completed() then
        if stored == nil or stored < year then
            q:resume()
            q:step(0)
            q:progress(0)
            q:param('')
        end
        return year
    end

    if stored ~= nil and stored < year then
        q:step(0)
        q:progress(0)
        q:param('')
    elseif stored == nil and (q:step() > 0 or q:progress() > 0) then
        -- Legacy in-progress without a year stamp: bind to this lunar year.
        q:param(tostring(year))
    end
    return year
end

-- Record the current lunar year as the completion stamp (call before/with complete).
function M.mark_completed_year(q)
    if q == nil then
        return
    end
    M.stamp_lunar_year(q)
end

-- Stamp or refresh the leading lunar year on an in-progress param (keeps "YEAR:rest").
function M.stamp_lunar_year(q)
    if q == nil then
        return
    end
    M.save_payload(q, M.payload(q))
end

function M.payload(q)
    local p = (q ~= nil and q:param()) or ''
    local rest = string.match(p, '^%d+:(.*)$')
    if rest ~= nil then
        return rest
    end
    if string.match(p, '^%d*$') ~= nil then
        return ''
    end
    return p
end

function M.save_payload(q, text)
    if text == nil or text == '' then
        q:param(tostring(M.lunar_year()))
        return
    end
    q:param(string.format('%d:%s', M.lunar_year(), text))
end

function M.seotdal_flags(q)
    local p = (q ~= nil and q:param()) or ''
    local y, w, d, b = string.match(p, '^(%d+):(%d+):(%d+):(%d+)$')
    if y ~= nil then
        return tonumber(w) or 0, tonumber(d) or 0, tonumber(b) or 0
    end
    -- Legacy "w:d:b" without year
    w, d, b = string.match(p, '^(%d+):(%d+):(%d+)$')
    return tonumber(w) or 0, tonumber(d) or 0, tonumber(b) or 0
end

function M.set_seotdal_flags(q, w, d, b)
    M.save_payload(q, string.format('%d:%d:%d', w, d, b))
end

-- 칠성당 입장/고사: 0,3,6,9,12,15,18,21
function M.is_triple_hour(hour)
    return (hour % 3) == 0
end

function M.set_pheasant_kill_penalty(me, seconds)
    if me == nil then
        return
    end
    local ts = now()
    if ts == nil or ts <= 0 then
        return
    end
    local quest = require('lib.quest')
    local q = quest.get_annual(me, quest.QUEST_BUDDHA_LANTERN) or me:start_quest(quest.QUEST_BUDDHA_LANTERN)
    if q == nil then
        return
    end
    M.save_payload(q, tostring(ts + (seconds or 3600)))
end

function M.pheasant_kill_penalty_remaining(me)
    if me == nil then
        return 0
    end
    local quest = require('lib.quest')
    local q = quest.get_annual(me, quest.QUEST_BUDDHA_LANTERN)
    if q == nil then
        return 0
    end
    local until_ts = tonumber(string.match(M.payload(q), '^(%d+)$'))
    if until_ts == nil then
        return 0
    end
    local ts = now()
    if ts == nil or ts <= 0 then
        return 0
    end
    if until_ts <= ts then
        return 0
    end
    return until_ts - ts
end

function M.wash_hair(me)
    if me == nil or not me:is(OBJECT_TYPE.CHARACTER) then
        return
    end

    local sel, list_btn = me:list(me, text('SCRIPT_LIB_FESTIVAL_8454C384'), {
        text('SCRIPT_LIB_FESTIVAL_AA210FCB'),
        text('SCRIPT_NPC_550_11102D9C'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel == nil then
        return
    end
    if sel ~= 1 then
        return
    end

    if me:isbuff("반짝반짝") then
        me:dialog(me, text('SCRIPT_LIB_FESTIVAL_8B2A50D1'), { prev = false, next = false })
        return
    end

    me:message(text('SCRIPT_LIB_FESTIVAL_5DE2F664'))
    me:buff("반짝반짝", 185)
end

return M
