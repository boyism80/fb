-- match: MATCH_2 (hunt)

local MATCH_DURATION_SECONDS = 600

local function finish_if_wiped(match)
    if match:state() ~= 'playing' then
        return
    end

    for _, ch in ipairs(match:members()) do
        if ch:state() ~= STATE.GHOST then
            return
        end
    end

    match:finish(5)
end

return {
    -- on_join = function(match, me)
    -- end,

    on_playing = function(match, me)
        match:duration(MATCH_DURATION_SECONDS, 5)
        local remaining = match:remaining()
        if remaining > 0 then
            me:timer(remaining, TIMER_TYPE.DECREASE)
            me:message(text('SCRIPT_MATCH_1_430E8135'), MESSAGE_TYPE.STATE)
        end
    end,

    on_death = function(match, me, killer)
        finish_if_wiped(match)
    end,

    on_leave = function(match)
        finish_if_wiped(match)
    end,

    on_end = function(match, me)
        me:timer(0, TIMER_TYPE.OFF)
        me:message(text('SCRIPT_MATCH_1_D22BC28D'), MESSAGE_TYPE.STATE)
    end
}
