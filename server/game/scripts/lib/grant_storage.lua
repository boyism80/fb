local M = {}

local function parse_positive_number(raw)
    if raw == nil or raw == '' then
        return nil
    end
    local n = math.tointeger(tonumber(raw))
    if n == nil or n <= 0 then
        return nil
    end
    return n
end

local function add_amount(me, npc, attachments, key, count, label)
    if count > math.maxinteger - attachments[key] then
        me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_797A6426', label, math.maxinteger),
            { prev = false, next = true })
        return
    end
    attachments[key] = attachments[key] + count
end

function M.handle(me, npc)
    if me:role() < ROLE.ADMIN then
        return true
    end

    local target_sel, btn = me:pursuit(npc, text('SCRIPT_LIB_GRANT_STORAGE_44188DFB'), { text('SCRIPT_LIB_GRANT_STORAGE_02A9B907'), text('SCRIPT_LIB_GRANT_STORAGE_9EF99B06') })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end

    local is_global = (target_sel == 1)
    local user_name = nil
    if is_global == false then
        user_name = me:input(npc, text('SCRIPT_LIB_GRANT_STORAGE_F239FCB9'))
        if user_name == nil or user_name == '' then
            me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_7B33B9C3'), { prev = false, next = true })
            return true
        end
    end

    local title = me:input(npc, text('SCRIPT_LIB_GRANT_STORAGE_B989DE58'))
    if title == nil or title == '' then
        me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_B566C91B'), { prev = false, next = true })
        return true
    end

    local message = me:input(npc, text('SCRIPT_LIB_GRANT_STORAGE_749212EC'))
    if message == nil or message == '' then
        me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_08633584'), { prev = false, next = true })
        return true
    end

    local attachments = {
        ['item'] = {},
        ['money'] = 0,
        ['exp'] = 0,
    }

    ::REWARD_MENU::
    local reward_sel, reward_btn = me:pursuit(npc, text('SCRIPT_LIB_GRANT_STORAGE_81EAC8AA'), {
        text('SCRIPT_LIB_GRANT_STORAGE_B62250FE'), text('SCRIPT_LIB_GRANT_STORAGE_E134585B'), text('SCRIPT_LIB_GRANT_STORAGE_3F79D51B'), text('SCRIPT_LIB_GRANT_STORAGE_D58FA73A'),
    })
    if reward_btn == DIALOG_RESULT.QUIT then
        return true
    end

    if reward_sel == 1 then
        local item_name = me:input(npc, text('SCRIPT_LIB_GRANT_STORAGE_2D7E61DE'))
        if item_name == nil or item_name == '' then
            if me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_FFBAD8EA'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto REWARD_MENU
        end
        local item_model = name2item(item_name, { locale = locale() })
        if item_model == nil then
            if me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_0015914F'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto REWARD_MENU
        end

        local count_raw = me:input(npc, text('SCRIPT_LIB_GRANT_STORAGE_185FD02A'))
        local count = parse_positive_number(count_raw)
        if count == nil then
            if me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_86C8F839'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto REWARD_MENU
        end

        local total = (attachments['item'][item_name] or 0) + count
        local items = {}
        for name, value in pairs(attachments['item']) do
            items[name] = value
        end
        items[item_name] = total

        local fits, reason, limit = me:check_storage_box({ item = items }, { locale = locale() })
        if fits then
            attachments['item'][item_name] = total
        elseif reason == 'slots' then
            if me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_4D891DB5', limit), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        elseif reason == 'capacity' then
            if me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_88BBD062', item_name, item_model:capacity()),
                    { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        else
            if me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_86C8F839'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        end
        goto REWARD_MENU
    elseif reward_sel == 2 then
        local count_raw = me:input(npc, text('SCRIPT_LIB_GRANT_STORAGE_C8CA4545'))
        local count = parse_positive_number(count_raw)
        if count == nil then
            if me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_E6A92C82'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto REWARD_MENU
        end
        add_amount(me, npc, attachments, 'exp', count, text('SCRIPT_LIB_GRANT_STORAGE_E134585B'))
        goto REWARD_MENU
    elseif reward_sel == 3 then
        local count_raw = me:input(npc, text('SCRIPT_LIB_GRANT_STORAGE_B7188017'))
        local count = parse_positive_number(count_raw)
        if count == nil then
            if me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_195E193E'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto REWARD_MENU
        end
        add_amount(me, npc, attachments, 'money', count, text('SCRIPT_LIB_GRANT_STORAGE_3F79D51B'))
        goto REWARD_MENU
    elseif reward_sel ~= 4 then
        return true
    end

    local payload = {}
    local has_item = false
    for _, _ in pairs(attachments['item']) do
        has_item = true
        break
    end
    if has_item then
        payload['item'] = attachments['item']
    end
    if attachments['money'] > 0 then
        payload['money'] = attachments['money']
    end
    if attachments['exp'] > 0 then
        payload['exp'] = attachments['exp']
    end

    if payload['item'] == nil and payload['money'] == nil and payload['exp'] == nil then
        me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_BEB52FA4'), { prev = false, next = true })
        return true
    end

    local ok = false
    local external_ref = nil
    local reason = nil
    ::SEND::
    local ref = nil
    ok, ref, reason = me:send_storage_box(user_name, title, message, payload, nil, external_ref, { locale = locale() })
    external_ref = ref or external_ref

    if ok then
        me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_D59E46F3'), { prev = false, next = true })
    elseif reason == 'not_found' then
        me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_924BF7D6', user_name or ''), { prev = false, next = true })
    elseif reason ~= nil then
        me:dialog(npc, text('SCRIPT_LIB_GRANT_STORAGE_5C4CB31A'), { prev = false, next = true })
    else
        local retry_sel, retry_btn = me:pursuit(npc, text('SCRIPT_LIB_GRANT_STORAGE_4EE1E4DE'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
        if retry_btn ~= DIALOG_RESULT.QUIT and retry_sel == 1 then
            goto SEND
        end
    end
    return true
end

return M
