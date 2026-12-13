local clan_fund = require('lib.clan_fund')

local M = {}

local ASSIGNABLE_ROLES = { CLAN_ROLE.MATE, CLAN_ROLE.OFFICER, CLAN_ROLE.DEPUTY }

local function find_nearby_character(me, name)
    for _, ch in pairs(me:nears(OBJECT_TYPE.CHARACTER)) do
        if ch:name() == name then
            return ch
        end
    end

    return nil
end

local function clan_master_name(clan)
    for _, member in pairs(clan:members()) do
        if member.role == CLAN_ROLE.MASTER then
            return member.name
        end
    end

    return nil
end

local function find_target_clan(me, npc, prompt)
    local target_name = me:input(npc, prompt)
    local found = find_nearby_character(me, target_name)
    if found == nil then
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_E18B4793'))
        return nil, nil
    end

    local target_clan = found:clan()
    if target_clan == nil then
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_ACC5ABBD'))
        return nil, nil
    end

    if clan_master_name(target_clan) ~= found:name() then
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_E18B4793'))
        return nil, nil
    end

    return found, target_clan
end

local function request_diplomacy(me, npc, found, target_clan, wait_message, confirm_message, success_message,
                                 fail_message, action)
    me:dialog(npc, wait_message, { immediate = true })

    local yes_or_no = found:menu(npc, confirm_message, { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') })
    if yes_or_no ~= 1 then
        me:dialog(npc, fail_message)
        return
    end

    local clan = me:clan()
    if clan == nil then
        found:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_CC5C982C'))
        return
    end

    local error = action(clan, target_clan)
    if error ~= nil then
        me:dialog(npc, error)
    else
        found:dialog(npc, success_message, { immediate = true })
        me:dialog(npc, success_message, { immediate = true })
    end
end

local function clan_registration(me, npc)
    local yes_or_no = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_0C339D20'), { text('SCRIPT_LIB_CLAN_NPC_887687A1'), text('SCRIPT_LIB_CLAN_NPC_BA64C7B7') })
    if yes_or_no ~= 1 then
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_23C172BD'))
        return
    end

    local name = me:input(npc, text('SCRIPT_LIB_CLAN_NPC_F1A09B17'))
    local error = me:create_clan(name)
    if error ~= nil then
        me:dialog(npc, error)
    else
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_8D8D2383'))
    end
end

local function clan_info(me, npc, clan)
    local selected = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_02204A81'),
        { text('SCRIPT_LIB_CLAN_NPC_F308BE23'), text('SCRIPT_LIB_CLAN_NPC_67873FB6'), text('SCRIPT_LIB_CLAN_NPC_36643231'), text('SCRIPT_LIB_CLAN_NPC_A92F856B') })
    if selected == nil then
        return
    end

    if selected == 1 then
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_78503D39'))
    elseif selected == 2 then
        local title = clan:title()
        local members = clan:members()
        local master_name = clan_master_name(clan)

        local lines = {
            text('SCRIPT_LIB_CLAN_NPC_A7F13A96', clan:name()),
            text('SCRIPT_LIB_CLAN_NPC_C98BA812', title ~= nil and title or text('SCRIPT_LIB_CLAN_NPC_D58FA73A')),
            text('SCRIPT_LIB_CLAN_NPC_1955F7D3', master_name ~= nil and master_name or text('SCRIPT_LIB_CLAN_NPC_8916B639')),
            text('SCRIPT_LIB_CLAN_NPC_1E17CF05', #members),
        }

        for _, member in pairs(members) do
            table.insert(lines, string.format(' - %s', member.name))
        end

        me:dialog(npc, table.concat(lines, '\n'))
    elseif selected == 3 then
        local allied_id = clan:allied_clan_id()
        if allied_id == nil then
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_DBE5F97E'))
        else
            local allied_clan = id2clan(allied_id)
            local allied_name = allied_clan ~= nil and allied_clan:name() or tostring(allied_id)
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_D61CB444', allied_name))
        end
    elseif selected == 4 then
        local enemy_ids = clan:enemy_clan_ids()
        if #enemy_ids == 0 then
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_0F940AB5'))
        else
            local names = {}
            for _, enemy_id in pairs(enemy_ids) do
                local enemy_clan = id2clan(enemy_id)
                table.insert(names, enemy_clan ~= nil and enemy_clan:name() or tostring(enemy_id))
            end
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_10D365DD', table.concat(names, '\n')))
        end
    end
end

local function clan_operation(me, npc, clan)
    local selected = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_5CC03B98'),
        { text('SCRIPT_LIB_CLAN_NPC_2CB50E9C'), text('SCRIPT_LIB_CLAN_NPC_AC907C1D'), text('SCRIPT_LIB_CLAN_NPC_5B1CC967'), text('SCRIPT_LIB_CLAN_NPC_6EB51765'), text(
            'SCRIPT_LIB_CLAN_NPC_C22A0CCC'), text('SCRIPT_LIB_CLAN_NPC_AF44693F'), text('SCRIPT_LIB_CLAN_NPC_016C9C2E') })
    if selected == nil then
        return
    end

    clan = me:clan()
    if clan == nil then
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_CC5C982C'))
        return
    end

    if selected == 1 then
        local title = me:input(npc, text('SCRIPT_LIB_CLAN_NPC_EAF1CAB1'))
        clan = me:clan()
        if clan == nil then
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_CC5C982C'))
            return
        end

        local error = clan:title(me, title)
        if error ~= nil then
            me:dialog(npc, error)
        else
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_A3E709E5'))
        end
    elseif selected == 2 then
        local name = me:input(npc, text('SCRIPT_LIB_CLAN_NPC_C8A9C61B'))
        local found = find_nearby_character(me, name)
        if found == nil then
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_0534DB9E'))
            return
        end

        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_4C12E9CC', found:name()), { immediate = true })

        local yes_or_no = found:menu(npc, text('SCRIPT_LIB_CLAN_NPC_D2050551', clan:name()),
            { text('SCRIPT_LIB_CLAN_NPC_746A2183'), text('SCRIPT_LIB_CLAN_NPC_DDCC4C5D') })
        if yes_or_no == 1 then
            clan = me:clan()
            if clan == nil then
                found:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_CC5C982C'))
                return
            end

            local error = clan:join(me, found:name())
            if error ~= nil then
                found:dialog(npc, error)
            else
                found:dialog(npc, text('MESSAGE_CLAN_JOINED_SUCCESS', clan:name()), { immediate = true })
                me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_960BBA2E', found:name()), { immediate = true })
            end
        else
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_D3106776', found:name()))
        end
    elseif selected == 3 then
        local name = me:input(npc, text('SCRIPT_LIB_CLAN_NPC_D08DC6BF'))
        clan = me:clan()
        if clan == nil then
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_CC5C982C'))
            return
        end

        local error = clan:kick(me, name)
        if error ~= nil then
            me:dialog(npc, error)
        else
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_CC09211A', name))
        end
    elseif selected == 4 then
        local name = me:input(npc, text('SCRIPT_LIB_CLAN_NPC_E848F667'))
        local role_selected, role_button = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_D5669DE9'),
            { text('MESSAGE_CLAN_ROLE_MATE'), text('MESSAGE_CLAN_ROLE_OFFICER'), text('MESSAGE_CLAN_ROLE_DEPUTY') })
        local role = ASSIGNABLE_ROLES[role_selected]
        if role_button == DIALOG_RESULT.QUIT or role == nil then
            return
        end
        local error = clan:change_role(me, name, role)
        if error ~= nil then
            me:dialog(npc, error)
        else
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_92E0E7E9', name))
        end
    elseif selected == 5 then
        local message = me:input(npc, text('SCRIPT_LIB_CLAN_NPC_494B4C99'))
        clan = me:clan()
        if clan == nil then
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_CC5C982C'))
            return
        end

        local error = clan:message(message)
        if error ~= nil then
            me:dialog(npc, error)
        end
    elseif selected == 6 then
        if clan:role(me:name()) ~= CLAN_ROLE.MASTER then
            me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_9FB03F9D'), { prev = false, next = false })
            return
        end
        clan_fund.withdraw(me, npc, clan)
    elseif selected == 7 then
        local yes_or_no = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_4B08505D', clan:name()),
            { text('SCRIPT_LIB_CLAN_NPC_3C2DDAAC'), text('SCRIPT_LIB_CLAN_NPC_CFEF357D') })
        if yes_or_no ~= 1 then
            return
        end

        local error = me:destroy_clan()
        if error ~= nil then
            me:dialog(npc, error)
        else
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_4C8DA01E'))
        end
    end
end

local function clan_diplomacy(me, npc, clan)
    local selected = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_1D96F846'),
        { text('SCRIPT_LIB_CLAN_NPC_DC134D35'), text('SCRIPT_LIB_CLAN_NPC_947CFDD1'), text('SCRIPT_LIB_CLAN_NPC_73937B0C'), text('SCRIPT_LIB_CLAN_NPC_5D9855C0') })
    if selected == nil then
        return
    end

    clan = me:clan()
    if clan == nil then
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_CC5C982C'))
        return
    end

    local clan_name = clan:name()

    if selected == 1 then
        if clan:allied_clan_id() ~= nil then
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_728A1A93'))
            return
        end

        local found, target_clan = find_target_clan(me, npc, text('SCRIPT_LIB_CLAN_NPC_D079A06A'))
        if found == nil then
            return
        end

        if target_clan:allied_clan_id() ~= nil then
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_C8B45EB3'))
            return
        end

        request_diplomacy(me, npc, found, target_clan,
            text('SCRIPT_LIB_CLAN_NPC_C554A570', target_clan:name(), found:name()),
            text('SCRIPT_LIB_CLAN_NPC_E6BFD585', clan_name),
            text('SCRIPT_LIB_CLAN_NPC_E3A68A93', clan_name, target_clan:name()),
            text('SCRIPT_LIB_CLAN_NPC_8A3A80E7', clan_name, target_clan:name()),
            function(c, target) return c:request_ally(me, target) end)
    elseif selected == 2 then
        local found, target_clan = find_target_clan(me, npc, text('SCRIPT_LIB_CLAN_NPC_A4613866'))
        if found == nil then
            return
        end

        if clan:allied_clan_id() ~= target_clan:id() then
            me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_587F3C90'))
            return
        end

        request_diplomacy(me, npc, found, target_clan,
            text('SCRIPT_LIB_CLAN_NPC_C0763789', target_clan:name(), found:name()),
            text('SCRIPT_LIB_CLAN_NPC_4099B805', clan_name),
            text('SCRIPT_LIB_CLAN_NPC_E70FECF1', clan_name, target_clan:name()),
            text('SCRIPT_LIB_CLAN_NPC_E6BA3F19', clan_name, target_clan:name()),
            function(c, target) return c:break_ally(me, target) end)
    elseif selected == 3 then
        local found, target_clan = find_target_clan(me, npc, text('SCRIPT_LIB_CLAN_NPC_3533C9C3'))
        if found == nil then
            return
        end

        request_diplomacy(me, npc, found, target_clan,
            text('SCRIPT_LIB_CLAN_NPC_D89235D3', target_clan:name(), found:name()),
            text('SCRIPT_LIB_CLAN_NPC_3D634B07', clan_name),
            text('SCRIPT_LIB_CLAN_NPC_25E8B83C', clan_name, target_clan:name()),
            text('SCRIPT_LIB_CLAN_NPC_CD504664', clan_name, target_clan:name()),
            function(c, target) return c:declare_enemy(me, target) end)
    elseif selected == 4 then
        local found, target_clan = find_target_clan(me, npc, text('SCRIPT_LIB_CLAN_NPC_B2208AA5'))
        if found == nil then
            return
        end

        request_diplomacy(me, npc, found, target_clan,
            text('SCRIPT_LIB_CLAN_NPC_E904D6DA', target_clan:name(), found:name()),
            text('SCRIPT_LIB_CLAN_NPC_3512DCDF', clan_name),
            text('SCRIPT_LIB_CLAN_NPC_409A0882', clan_name, target_clan:name()),
            text('SCRIPT_LIB_CLAN_NPC_3518DC98', clan_name, target_clan:name()),
            function(c, target) return c:end_enemy(me, target) end)
    end
end

local function clan_leave(me, npc, clan)
    local yes_or_no = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_BBEEB358'), { text('SCRIPT_LIB_CLAN_NPC_6DC53EA1'), text('MESSAGE_NO') })
    if yes_or_no ~= 1 then
        return
    end

    local error = clan:leave(me)
    if error ~= nil then
        me:dialog(npc, error)
    else
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_82D4316C'))
    end
end

function M.on_click(me, npc)
    local clan = me:clan()
    if clan == nil then
        clan_registration(me, npc)
        return
    end

    local selected = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_4F604C01'),
        { text('SCRIPT_LIB_CLAN_NPC_85143E68'), text('SCRIPT_LIB_CLAN_NPC_3AF669F1'), text('SCRIPT_LIB_CLAN_NPC_340A73EA'), text('SCRIPT_LIB_CLAN_NPC_76EBF3C6') })
    if selected == nil then
        return
    end

    clan = me:clan()
    if clan == nil then
        me:dialog(npc, text('SCRIPT_LIB_CLAN_NPC_CC5C982C'))
        return
    end

    if selected == 1 then
        clan_info(me, npc, clan)
    elseif selected == 2 then
        clan_operation(me, npc, clan)
    elseif selected == 3 then
        clan_diplomacy(me, npc, clan)
    elseif selected == 4 then
        clan_leave(me, npc, clan)
    end
end

return M
