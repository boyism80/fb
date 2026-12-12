local M = {}

function M.withdraw(me, npc_obj, clan)
    if clan:money() == 0 then
        me:dialog(npc_obj, text('SCRIPT_LIB_CLAN_FUND_514A81F0'), { prev = false, next = false })
        return
    end
    local amount = me:input(npc_obj,
        text('SCRIPT_LIB_CLAN_FUND_691124FA', clan:name(), clan:money()))
    if amount == nil then
        return
    end
    amount = math.tointeger(tonumber(amount))
    if amount == nil or amount < 0 then
        me:dialog(npc_obj, text('SCRIPT_LIB_CLAN_FUND_464ECCB2'), { prev = false, next = false })
        return
    end
    if amount == 0 then
        return
    end
    if clan:money() < amount then
        me:dialog(npc_obj, text('SCRIPT_LIB_CLAN_FUND_FF0ED3F6'), { prev = false, next = false })
        return
    end
    local applied = me:withdraw_clan_money(amount)
    if applied == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CLAN_FUND_4F63F4E8'), { prev = false, next = false })
    elseif applied == false then
        me:dialog(npc_obj, text('SCRIPT_LIB_CLAN_FUND_B8CCEC4B'), { prev = false, next = false })
    else
        me:message(text('SCRIPT_LIB_CLAN_FUND_3B493F8C', amount), MESSAGE_TYPE.NOTIFY)
        me:message(text('SCRIPT_LIB_CLAN_FUND_EE073949', amount), MESSAGE_TYPE.NOTIFY)
        me:dialog(npc_obj, text('SCRIPT_LIB_CLAN_FUND_A0AB49A2', amount),
            { prev = false, next = false })
    end
end

return M
