local M = {}

local RECEIVE_FAILURES = {
    not_found = '이미 정리된 보상입니다.',
    already_received = '이미 수령한 보상입니다.',
    expired = '수령 기간이 지난 보상입니다.',
    inventory_full = '소지품이 가득 차서 보상을 받을 수 없습니다. 소지품을 비우고 다시 시도해주세요.',
}

function M.handle(me, npc)
    local entries = nil
    local current_entry = nil

    local function has_attachments(entry)
        return entry.attachments ~= nil and #entry.attachments > 0
    end

    local function build_reward_text(entry)
        local lines = {}
        if has_attachments(entry) then
            for _, attachment in ipairs(entry.attachments) do
                local params = attachment.Params
                if attachment.Header == 'item' and params and #params >= 2 then
                    local id = params[1]
                    local count = params[2]
                    local model = id2item(id)
                    local name = nil
                    if model ~= nil then
                        name = model:name()
                    else
                        name = text('SCRIPT_LIB_STORAGE_2C639B4B', id)
                    end

                    if count ~= nil and count >= 2 then
                        table.insert(lines, string.format(' - %s x%d', name, count))
                    else
                        table.insert(lines, string.format(' - %s', name))
                    end
                elseif attachment.Header == 'money' and params and #params >= 1 then
                    table.insert(lines, text('SCRIPT_LIB_STORAGE_7EA815CB', params[1]))
                elseif attachment.Header == 'exp' and params and #params >= 1 then
                    table.insert(lines, text('SCRIPT_LIB_STORAGE_E698899A', params[1]))
                end
            end
        end

        if #lines == 0 then
            return '\n\n보상: 없음'
        end

        return '\n\n보상:\n' .. table.concat(lines, '\n')
    end

    local function build_detail_message(entry)
        local expire_text = ''
        if entry.expired_date then
            expire_text = text('SCRIPT_LIB_STORAGE_13659494', entry.expired_date)
        end

        local reward_text = ''
        local status_text = ''

        if has_attachments(entry) then
            reward_text = build_reward_text(entry)
            local received_text = entry.received and '수령 완료' or '수령 가능'
            status_text = text('SCRIPT_LIB_STORAGE_99CCADD1', received_text)
        end

        return string.format('%s%s%s%s', entry.message, expire_text, reward_text, status_text)
    end

    ::STORAGE_LIST::
    entries = me:storage_entries()
    if entries == nil or #entries == 0 then
        local button = me:dialog(npc, text('SCRIPT_LIB_STORAGE_34AA5D79'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            return true
        end
        return true
    end

    local entry_list = {}
    for _, entry in ipairs(entries) do
        table.insert(entry_list, entry.title ~= nil and entry.title ~= '' and entry.title or entry.message)
    end

    local entry_index, button = me:pursuit(npc, '통합보관함', entry_list)
    if entry_index == nil or button == DIALOG_RESULT.QUIT then
        return true
    end

    current_entry = entries[entry_index]
    if current_entry == nil then
        return true
    end

    ::ENTRY_DETAIL::
    local detail_header = current_entry.title ~= nil and current_entry.title ~= '' and current_entry.title or '보관함 보상'
    local detail_message = build_detail_message(current_entry)

    if not has_attachments(current_entry) then
        local detail_button = me:dialog(npc, detail_header .. '\n' .. detail_message, { prev = true, next = true })
        if detail_button == DIALOG_RESULT.QUIT then
            return false
        end
        if detail_button == DIALOG_RESULT.PREV then
            goto STORAGE_LIST
        end
        goto STORAGE_LIST
    end

    local detail_button = me:dialog(npc, detail_header .. '\n' .. detail_message, { prev = true, next = true })
    if detail_button == DIALOG_RESULT.QUIT then
        return false
    end
    if detail_button == DIALOG_RESULT.PREV then
        goto STORAGE_LIST
    end
    if detail_button ~= DIALOG_RESULT.NEXT then
        goto STORAGE_LIST
    end

    if current_entry.received then
        goto STORAGE_LIST
    end

    ::RECEIVE_CONFIRM::
    local receive_selected, receive_button = me:pursuit(npc, '보상을 수령하시겠습니까?', { text('MESSAGE_YES'), text('MESSAGE_NO') })
    if receive_button == DIALOG_RESULT.QUIT then
        return true
    end
    if receive_selected ~= 1 then
        goto STORAGE_LIST
    end

    local success, reason = me:receive_storage_reward(current_entry.id)
    if success then
        local button = me:dialog(npc, text('SCRIPT_LIB_STORAGE_D38900FA'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto STORAGE_LIST
        end
    else
        local failure = RECEIVE_FAILURES[reason] or '보상을 수령하지 못했습니다. 잠시 후 다시 시도해주세요.'
        local button = me:dialog(npc, failure, { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto STORAGE_LIST
        end
    end
    goto STORAGE_LIST
end

return M
