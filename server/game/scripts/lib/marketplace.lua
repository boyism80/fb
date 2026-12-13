local M = {}

function M.handle(me, npc)
    ::MARKETPLACE_MENU::
    local marketplace_selected, button = me:pursuit(npc, text('SCRIPT_LIB_MARKETPLACE_D61F20DB'),
        { text('SCRIPT_LIB_MARKETPLACE_4F5A3F69'), text('SCRIPT_LIB_MARKETPLACE_1AC11E9B'), text('SCRIPT_LIB_MARKETPLACE_19B2D19B') })
    if button == DIALOG_RESULT.QUIT then
        return true
    end

    if marketplace_selected == 1 then
        local result = M.search(me, npc)
        if result == false then
            return false
        end
        goto MARKETPLACE_MENU
    elseif marketplace_selected == 2 then
        local result = M.list(me, npc)
        if result == false then
            return false
        end
        goto MARKETPLACE_MENU
    elseif marketplace_selected == 3 then
        local result = M.cancel(me, npc)
        if result == false then
            return false
        end
        goto MARKETPLACE_MENU
    end
    return true
end

function M.search(me, npc)
    ::MARKETPLACE_SEARCH::
    local item_name_input = me:input(npc, text('SCRIPT_LIB_MARKETPLACE_51A984BB'))
    if item_name_input == nil or item_name_input == '' then
        return
    end

    local search_option = {}
    search_option.item_name = item_name_input
    search_option.page = 1

    local error, result = me:marketplace_search(search_option)
    if error ~= nil then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_67071053', error), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto MARKETPLACE_SEARCH
        end
        return true
    end

    if result == nil or result.listings == nil or #result.listings == 0 then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_300D3CAC'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto MARKETPLACE_SEARCH
        end
        return true
    end

    local use_buy_ui = (me:client_version() == 651 and me:ui_mode() == 1)
    local rows = {}
    local listing_by_row = {}
    local item_list = {}
    local listing_map = {}

    for _, listing in ipairs(result.listings) do
        local item_model = id2item(listing.item_data.model)
        if item_model ~= nil then
            local item_name = item_model:name()
            if listing_map[item_name] == nil then
                listing_map[item_name] = {}
            end
            table.insert(listing_map[item_name], listing)
            table.insert(item_list, { item_name, listing.price })

            local count = listing.item_data.count or 0
            if count < 0 then
                count = 0
            elseif count > 255 then
                count = 255
            end

            local percent = nil
            if item_model:attr(ITEM_ATTRIBUTE.EQUIPMENT) and listing.item_data.durability ~= nil then
                local max_durability = item_model:durability()
                if max_durability ~= nil and max_durability > 0 then
                    percent = math.floor((listing.item_data.durability / max_durability) * 100)
                    if percent < 0 then
                        percent = 0
                    elseif percent > 255 then
                        percent = 255
                    end
                end
            end

            table.insert(rows, {
                model = item_model,
                price = listing.price,
                count = count,
                percent = percent,
            })
            table.insert(listing_by_row, listing)
        end
    end

    if #rows == 0 then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_300D3CAC'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto MARKETPLACE_SEARCH
        end
        return true
    end

    local msg = text('SCRIPT_LIB_MARKETPLACE_94F7659F')
    local selected_listing = nil
    local client_count = nil

    if use_buy_ui then
        -- 6.51 NEW: one row per listing; client prompts for quantity
        local selected, count = me:buy(npc, msg, rows)
        if selected == nil then
            return false
        end
        selected_listing = listing_by_row[selected]
        if selected_listing == nil then
            return false
        end
        client_count = tonumber(count)
    else
        local selected = me:item(npc, msg, item_list)
        if selected == nil then
            return false
        end

        local selected_pair = item_list[selected]
        if selected_pair == nil then
            return false
        end

        local selected_name = selected_pair[1]
        if selected_name == nil or listing_map[selected_name] == nil or #listing_map[selected_name] == 0 then
            goto MARKETPLACE_SEARCH
        end

        local candidates = listing_map[selected_name]
        if #candidates == 1 then
            selected_listing = candidates[1]
        else
            local listing_list = {}
            for _, listing in ipairs(candidates) do
                local item_model = id2item(listing.item_data.model)
                local item_name = text('SCRIPT_LIB_MARKETPLACE_2428D781')
                if item_model ~= nil then
                    item_name = item_model:name()
                end

                local display_text = item_name
                if item_model ~= nil then
                    if item_model:attr(ITEM_ATTRIBUTE.EQUIPMENT) and listing.item_data.durability ~= nil then
                        local max_durability = item_model:durability()
                        if max_durability ~= nil and max_durability > 0 then
                            local durability_percent = math.floor((listing.item_data.durability / max_durability) * 100)
                            display_text = string.format('%s(%d%%)', item_name, durability_percent)
                        end
                    elseif item_model:attr(ITEM_ATTRIBUTE.BUNDLE) then
                        display_text = text('SCRIPT_LIB_MARKETPLACE_6604DB27', item_name, listing.item_data.count)
                    end
                end

                display_text = text('SCRIPT_LIB_MARKETPLACE_CF7B82B0', display_text, listing.price)
                table.insert(listing_list, display_text)
            end

            local selected_display, button = me:pursuit(npc, text('SCRIPT_LIB_MARKETPLACE_E00F2327'), listing_list)
            if selected_display == nil or button == DIALOG_RESULT.QUIT then
                return false
            end

            selected_listing = candidates[selected_display]
            if selected_listing == nil then
                return false
            end
        end
    end

    local selected_model = id2item(selected_listing.item_data.model)
    local purchase_count = 1
    if selected_model ~= nil and selected_model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        if use_buy_ui then
            purchase_count = client_count or 1
            if purchase_count <= 0 or purchase_count > selected_listing.item_data.count then
                local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_A0214D9E'), { prev = true, next = true })
                if button == DIALOG_RESULT.QUIT then
                    return false
                end
                if button == DIALOG_RESULT.PREV then
                    goto MARKETPLACE_SEARCH
                end
                goto MARKETPLACE_SEARCH
            end
        else
            local max_count = selected_listing.item_data.count
            local count_input = me:input(npc, text('SCRIPT_LIB_MARKETPLACE_B2DAB449', max_count))
            if count_input == nil then
                goto MARKETPLACE_SEARCH
            end

            purchase_count = tonumber(count_input)
            if purchase_count == nil or purchase_count <= 0 or purchase_count > selected_listing.item_data.count then
                local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_A0214D9E'), { prev = true, next = true })
                if button == DIALOG_RESULT.QUIT then
                    return false
                end
                if button == DIALOG_RESULT.PREV then
                    goto MARKETPLACE_SEARCH
                end
                goto MARKETPLACE_SEARCH
            end
        end
    end

    local warning_messages = {}
    if selected_model ~= nil then
        if selected_model:attr(ITEM_ATTRIBUTE.EQUIPMENT) and selected_listing.item_data.durability ~= nil then
            local max_durability = selected_model:durability()
            if max_durability ~= nil and max_durability > 0 then
                local durability_percent = (selected_listing.item_data.durability / max_durability) * 100
                if durability_percent < 100 then
                    table.insert(warning_messages, text('SCRIPT_LIB_MARKETPLACE_20043141', math.floor(durability_percent)))
                end
            end
        end

        if selected_model:attr(ITEM_ATTRIBUTE.EQUIPMENT) and selected_model:attr(ITEM_ATTRIBUTE.WEAPON) then
            if selected_listing.item_data.custom_name ~= nil and selected_listing.item_data.custom_name ~= '' then
                table.insert(warning_messages, text('SCRIPT_LIB_MARKETPLACE_187751FD', selected_listing.item_data.custom_name))
            end
        end

        if selected_model:attr(ITEM_ATTRIBUTE.CONSUME) then
            local model_durability = selected_model:durability()
            if model_durability == nil then
                model_durability = 0
            end
            if selected_listing.item_data.durability ~= nil and selected_listing.item_data.durability ~= model_durability then
                table.insert(warning_messages,
                    text('SCRIPT_LIB_MARKETPLACE_0BB39837', selected_listing.item_data.durability, model_durability))
            end
        end
    end

    local show_total_confirm = purchase_count > 1
    if show_total_confirm or #warning_messages > 0 then
        local confirm_text = ''
        if #warning_messages > 0 then
            confirm_text = text('SCRIPT_LIB_MARKETPLACE_81CED5CE')
            for _, msg in ipairs(warning_messages) do
                confirm_text = confirm_text .. '- ' .. msg .. '\n'
            end
            confirm_text = confirm_text .. '\n'
        end
        if show_total_confirm then
            local item_name = text('SCRIPT_LIB_MARKETPLACE_B62250FE')
            if selected_model ~= nil then
                item_name = selected_model:name()
            end
            local total_price = selected_listing.price * purchase_count
            confirm_text = text('SCRIPT_LIB_MARKETPLACE_DECB2530', confirm_text, item_name, purchase_count, total_price)
        end
        confirm_text = text('SCRIPT_LIB_MARKETPLACE_5093C820', confirm_text)

        local confirm_selected, confirm_button = me:pursuit(npc, confirm_text, { text('MESSAGE_YES'), text('MESSAGE_NO') })
        if confirm_button == DIALOG_RESULT.QUIT then
            return false
        end
        if confirm_selected ~= 1 then
            goto MARKETPLACE_SEARCH
        end
    end

    local purchase_error, purchase_result = me:marketplace_purchase(selected_listing.id, purchase_count)
    if purchase_error ~= nil then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_BF1EE913', purchase_error), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto MARKETPLACE_SEARCH
        end
        return true
    end

    local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_B92CFBA5'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto MARKETPLACE_SEARCH
    end
    return true
end

function M.list(me, npc)
    ::MARKETPLACE_LIST::
    local slots = {}
    local items = {}
    for slot, item in pairs(me:items()) do
        if item ~= nil then
            local model = item:model()
            if model ~= nil and model:trade() then
                local item_name = model:name()
                if item:count() > 1 then
                    item_name = string.format('%s x%d', item_name, item:count())
                end
                table.insert(slots, slot)
                items[slot] = item
            end
        end
    end

    if #slots == 0 then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_A2EE8BFE'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            return true
        end
        return true
    end

    local slot_index = me:slot(npc, text('SCRIPT_LIB_MARKETPLACE_7300623A'), slots)
    if slot_index == nil then
        return
    end

    local selected_item = items[slot_index]
    if selected_item == nil then
        return
    end
    local selected_model = selected_item:model()
    if selected_model == nil or not selected_model:trade() then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_6AFF8894'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto MARKETPLACE_LIST
        end
        goto MARKETPLACE_LIST
    end
    local count = 1

    if selected_model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        local count_input = me:input(npc, text('SCRIPT_LIB_MARKETPLACE_D6E8C86B'))
        if count_input == nil then
            goto MARKETPLACE_LIST
        end

        count = math.tointeger(tonumber(count_input))
        if count == nil or count <= 0 or count > selected_item:count() then
            local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_A0214D9E'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return false
            end
            if button == DIALOG_RESULT.PREV then
                goto MARKETPLACE_LIST
            end
            goto MARKETPLACE_LIST
        end
    end

    local price_input = me:input(npc, text('SCRIPT_LIB_MARKETPLACE_53D9669B'))
    if price_input == nil then
        goto MARKETPLACE_LIST
    end

    local price = math.tointeger(tonumber(price_input))
    if price == nil or price <= 0 or price > math.maxinteger // count then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_1FBEB74F'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto MARKETPLACE_LIST
        end
        goto MARKETPLACE_LIST
    end

    local total_sale_amount = count * price
    local listing_fee = math.floor(total_sale_amount * CONST.MARKETPLACE.LISTING_FEE)

    local fee_message = text('SCRIPT_LIB_MARKETPLACE_D077D0B5', math.floor(CONST.MARKETPLACE.LISTING_FEE * 100 + 0.5), listing_fee)
    local confirm_selected, confirm_button = me:pursuit(npc, fee_message, { text('MESSAGE_YES'), text('MESSAGE_NO') })
    if confirm_button == DIALOG_RESULT.QUIT then
        return false
    end

    if confirm_selected ~= 1 then
        goto MARKETPLACE_LIST
    end

    local list_error, list_result = me:marketplace_list(slot_index, selected_model:id(), count, price)
    if list_error ~= nil then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_E7AD8F2E', list_error), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto MARKETPLACE_LIST
        end
        return true
    end

    local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_A80692E6'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto MARKETPLACE_LIST
    end
    return true
end

function M.cancel(me, npc)
    ::MARKETPLACE_CANCEL::
    local my_listings_option = {}
    my_listings_option.seller_id = me:uid()
    my_listings_option.page = 1

    local error, result = me:marketplace_search(my_listings_option)
    if error ~= nil then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_2191BEAE', error), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            return true
        end
        return true
    end

    if result == nil or result.listings == nil or #result.listings == 0 then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_29C00F3F'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            return true
        end
        return true
    end

    local item_list = {}
    local listing_map = {}
    for i, listing in ipairs(result.listings) do
        local item_model = id2item(listing.item_data.model)
        if item_model ~= nil then
            local item_name = item_model:name()
            if listing_map[item_name] == nil then
                listing_map[item_name] = {}
            end
            table.insert(listing_map[item_name], listing)
            table.insert(item_list, { item_name, listing.price })
        end
    end

    if #item_list == 0 then
        local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_29C00F3F'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            return true
        end
        return true
    end

    local selected = me:item(npc, text('SCRIPT_LIB_MARKETPLACE_EFA342B0'), item_list)
    if selected == nil then
        return false
    end

    local selected_pair = item_list[selected]
    if selected_pair == nil then
        return false
    end

    local selected_name = selected_pair[1]
    if selected_name == nil or listing_map[selected_name] == nil or #listing_map[selected_name] == 0 then
        goto MARKETPLACE_CANCEL
    end

    local selected_listing = nil
    local candidates = listing_map[selected_name]
    if #candidates == 1 then
        selected_listing = candidates[1]
    else
        local listing_list = {}
        for i, listing in ipairs(candidates) do
            local item_model = id2item(listing.item_data.model)
            local item_name = text('SCRIPT_LIB_MARKETPLACE_2428D781')
            if item_model ~= nil then
                item_name = item_model:name()
            end

            local display_text = text('SCRIPT_LIB_MARKETPLACE_CF7B82B0', item_name, listing.price)
            table.insert(listing_list, display_text)
        end

        local cancel_selected, cancel_button = me:pursuit(npc, text('SCRIPT_LIB_MARKETPLACE_E00F2327'), listing_list)
        if cancel_selected == nil or cancel_button == DIALOG_RESULT.QUIT then
            return false
        end

        selected_listing = candidates[cancel_selected]
        if selected_listing == nil then
            return false
        end
    end

    local confirm_selected, confirm_button = me:pursuit(npc, text('SCRIPT_LIB_MARKETPLACE_1D593F91'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
    if confirm_button == DIALOG_RESULT.QUIT then
        return false
    end

    if confirm_selected ~= 1 then
        goto MARKETPLACE_CANCEL
    end

    local cancel_error, cancel_result = me:marketplace_cancel(selected_listing.id)
    if cancel_error ~= nil then
        local button = me:dialog(npc, cancel_error, { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return false
        end
        if button == DIALOG_RESULT.PREV then
            goto MARKETPLACE_CANCEL
        end
        goto MARKETPLACE_CANCEL
    end

    local button = me:dialog(npc, text('SCRIPT_LIB_MARKETPLACE_2D568C6A'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return false
    end
    if button == DIALOG_RESULT.PREV then
        goto MARKETPLACE_CANCEL
    end
    goto MARKETPLACE_CANCEL
end

return M
