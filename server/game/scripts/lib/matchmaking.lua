local M = {}

local function queues()
    return {
        { type = MATCH_TYPE.MATCH_1, label = text('SCRIPT_LIB_MATCHMAKING_1B428709') },
        { type = MATCH_TYPE.MATCH_2, label = text('SCRIPT_LIB_MATCHMAKING_ACB8F634') },
    }
end

local function is_group_master(me)
    local group = me:group()
    if group == nil then
        return true
    end
    return group:master() == me:name()
end

function M.handle(me, npc)
    local mm = me:matchmaker()

    if is_cross() and not mm:queued() then
        me:dialog(npc, text('MESSAGE_MATCH_CROSS_REGISTER'), { prev = false, next = true })
        return true
    end

    if not is_group_master(me) then
        me:dialog(npc, text('SCRIPT_LIB_MATCHMAKING_590DA148'), { prev = false, next = true })
        return true
    end

    if mm:queued() then
        local selected, button = me:pursuit(npc, text('SCRIPT_LIB_MATCHMAKING_840F48D8'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
        if button == DIALOG_RESULT.QUIT then
            return true
        end
        if selected == 1 then
            local err = mm:dequeue()
            if err ~= nil then
                me:dialog(npc, err, { prev = false, next = true })
            end
        end
        return true
    end

    local labels = {}
    for _, queue in ipairs(queues()) do
        labels[#labels + 1] = queue.label
    end

    ::MATCHMAKING_TYPE::
    local selected, button = me:pursuit(npc, text('SCRIPT_LIB_MATCHMAKING_DE65762E'), labels)
    if selected == nil or button == DIALOG_RESULT.QUIT then
        return true
    end

    local queue = queues()[selected]
    if queue == nil then
        return true
    end

    local confirm_selected, confirm_button = me:pursuit(npc, text('SCRIPT_LIB_MATCHMAKING_76F9EE3F', queue.label),
        { text('MESSAGE_YES'), text('MESSAGE_NO') })
    if confirm_button == DIALOG_RESULT.QUIT then
        return true
    end
    if confirm_selected ~= 1 then
        return true
    end

    local err = mm:enqueue(queue.type)
    if err ~= nil then
        me:dialog(npc, err, { prev = false, next = true })
        return true
    end

    return false
end

return M
