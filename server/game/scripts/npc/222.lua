-- npc: 주례사

local function marriage_npc(me, npc)
    local m = me:marriage()
    local selected, button = me:pursuit(npc, text('SCRIPT_NPC_222_4F604C01'), { text('SCRIPT_NPC_222_3A43D4C0'), text('SCRIPT_NPC_222_A5E191C4') })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    if selected == 1 then
        local min_level = CONST.MARRIAGE.MIN_LEVEL
        if m.married then
            me:dialog(npc, text('MESSAGE_MARRIAGE_ALREADY'))
            return
        end
        if not m.remarryable then
            me:dialog(npc, text('MESSAGE_MARRIAGE_WAIT'))
            return
        end
        if me:level() < min_level then
            me:dialog(npc, text('MESSAGE_MARRIAGE_LEVEL', min_level))
            return
        end

        local name = me:input(npc, text('SCRIPT_NPC_222_6A3FCA77'))
        if name == nil or name == '' then
            return
        end

        if name == me:name() then
            me:dialog(npc, text('MESSAGE_MARRIAGE_SELF'))
            return
        end

        local found = nil
        for _, ch in pairs(me:nears(OBJECT_TYPE.CHARACTER)) do
            if ch:name() == name then
                found = ch
                break
            end
        end

        if found == nil then
            me:dialog(npc, text('SCRIPT_NPC_222_D066D2EB', name))
            return
        end

        if found:world() ~= me:world() then
            me:dialog(npc, text('MESSAGE_MARRIAGE_CROSS_SERVER'))
            return
        end

        if found:gender() == me:gender() then
            me:dialog(npc, text('MESSAGE_MARRIAGE_SAME_GENDER'))
            return
        end

        local target_m = found:marriage()
        if target_m.married then
            me:dialog(npc, text('MESSAGE_MARRIAGE_ALREADY_PARTNER'))
            return
        end
        if not target_m.remarryable then
            me:dialog(npc, text('MESSAGE_MARRIAGE_PARTNER_WAIT'))
            return
        end
        if found:level() < min_level then
            me:dialog(npc, text('MESSAGE_MARRIAGE_PARTNER_LEVEL', min_level))
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_222_82BE116B', found:name()), { immediate = true })
        local yes_or_no = found:menu(npc, text('SCRIPT_NPC_222_CCA62295', me:name()), { text('SCRIPT_NPC_222_A842629A'), text('SCRIPT_NPC_222_8152FF36') })
        if yes_or_no == 1 then
            local err = me:marry(found)
            if err ~= nil then
                me:dialog(npc, err, { immediate = true })
                found:dialog(npc, err, { immediate = true })
            else
                me:dialog(npc, text('SCRIPT_NPC_222_625C1646', found:name()), { immediate = true })
                found:dialog(npc, text('SCRIPT_NPC_222_625C1646', me:name()), { immediate = true })
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_222_02DED077', found:name()))
        end
    elseif selected == 2 then
        if not m.married then
            me:dialog(npc, text('MESSAGE_DIVORCE_NOT_MARRIED'))
            return
        end

        if id2ch(m.spouse_id, me) == nil then
            me:dialog(npc, text('SCRIPT_ITEM_10529_1B9244A5', m.spouse_name))
            return
        end

        local spouse = nil
        for _, ch in pairs(me:nears(OBJECT_TYPE.CHARACTER)) do
            if ch:uid() == m.spouse_id then
                spouse = ch
                break
            end
        end
        if spouse == nil then
            me:dialog(npc, text('MESSAGE_DIVORCE_SAME_PLACE'))
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_222_82BE116B', spouse:name()), { immediate = true })
        local yes_or_no = spouse:menu(npc, text('SCRIPT_NPC_222_F40DEF32', me:name()), { text('SCRIPT_NPC_222_A842629A'), text('SCRIPT_NPC_222_8152FF36') })
        if yes_or_no == 1 then
            local err = me:divorce()
            if err ~= nil then
                me:dialog(npc, err, { immediate = true })
                spouse:dialog(npc, err, { immediate = true })
            else
                me:dialog(npc, text('SCRIPT_NPC_222_62729E37'), { immediate = true })
                spouse:dialog(npc, text('SCRIPT_NPC_222_62729E37'), { immediate = true })
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_222_02DED077', spouse:name()))
        end
    end
end

return {
    on_click = function(me, npc)
        marriage_npc(me, npc)
    end
}
