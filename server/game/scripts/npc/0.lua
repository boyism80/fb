-- npc: 낙랑
local quest = require('lib.quest')
local npc_lib = require('lib.npc')

local function main(me, npc)
    npc_lib.nakrang_intro(me, npc)
end

local function sample_group(me, npc)
    local selected = me:menu(npc, text('SCRIPT_NPC_0_08109E41'), { text('SCRIPT_NPC_0_259693A6'), text('SCRIPT_NPC_0_15013D54') })
    if selected == nil then
        return
    end

    if selected == 1 then
        local name = me:input(npc, text('SCRIPT_NPC_0_7B61CC00'))
        local group = me:group()
        if group == nil then
            if me:create_group(name) then
                me:dialog(npc, text('SCRIPT_NPC_0_C5E51660'))
            end
        else
            local found = nil
            for _, member in pairs(group:members()) do
                if member == name then
                    found = member
                    break
                end
            end

            local error = group:toggle(me, name)
            if error == nil then
                if found == nil then
                    me:dialog(npc, text('SCRIPT_NPC_0_FC65D0D3'))
                else
                    me:dialog(npc, text('SCRIPT_NPC_0_35446754'))
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_0_4F59BC96'))
            end
        end
    elseif selected == 2 then
        local group = me:group()
        if group == nil then
            me:dialog(npc, text('SCRIPT_NPC_0_E481E45C'))
            return
        end

        local message = me:input(npc, text('SCRIPT_NPC_0_96330A61'))
        group = me:group()
        if group == nil then
            me:dialog(npc, text('SCRIPT_NPC_0_E481E45C'))
            return
        end

        group:message(message, MESSAGE_TYPE.NOTIFY)
    else
        me:chat('invalid selected')
    end
end

local function sample_clan(me, npc)
    local clan = me:clan()
    if clan == nil then
        local name = me:input(npc, text('SCRIPT_NPC_0_5682F67C'))
        local error = me:create_clan(name)
        if error ~= nil then
            me:dialog(npc, error)
        else
            me:dialog(npc, text('SCRIPT_NPC_0_3C3803F0'))
        end
    else
        local clan_name = clan:name()
        ::NPC_0_0001::
        local selected, list_btn = me:list(npc, text('SCRIPT_NPC_0_08A77E48', clan_name),
            { text('SCRIPT_NPC_0_393855D9'), text('SCRIPT_NPC_0_016C9C2E'), text('SCRIPT_NPC_0_5F2B1412'), text('SCRIPT_NPC_0_76EBF3C6'), text('SCRIPT_NPC_0_F577D980'), text(
                'SCRIPT_NPC_0_C13DE0A5'), text('SCRIPT_NPC_0_5BBE15B7') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if selected == nil then
            return
        end

        clan = me:clan()
        if clan == nil then
            me:dialog(npc, text('SCRIPT_NPC_0_B2B6F37F'))
            return
        end

        if selected == 1 then
            local title = me:input(npc, text('SCRIPT_NPC_0_43744E09'), { top = text('SCRIPT_NPC_0_7034BD2C'), bottom = text('SCRIPT_LIB_NPC_D6951045'), maxlen = 12, prev = true })
            if title == DIALOG_RESULT.QUIT then
                return
            end
            if title == DIALOG_RESULT.PREV then
                goto NPC_0_0001
            end
            if type(title) ~= 'string' or title == '' then
                return
            end
            clan = me:clan()
            if clan == nil then
                me:dialog(npc, text('SCRIPT_NPC_0_B2B6F37F'))
                return
            end

            local error = clan:title(me, title)
            if error ~= nil then
                me:dialog(npc, error)
            else
                me:dialog(npc, text('SCRIPT_NPC_0_B416E631'))
            end
        elseif selected == 2 then
            local error = me:destroy_clan()
            if error ~= nil then
                me:dialog(npc, error)
            else
                me:dialog(npc, text('SCRIPT_NPC_0_15025D68'))
            end

        elseif selected == 3 then
            local name = me:input(npc, text('SCRIPT_NPC_0_A110CB60'))
            local found = nil
            for _, ch in pairs(me:nears(OBJECT_TYPE.CHARACTER)) do
                if ch:name() == name then
                    found = ch
                    break
                end
            end

            if found == nil then
                me:dialog(npc, text('SCRIPT_NPC_0_B03AD99F'))
                return
            end

            local yes_or_no = found:menu(npc, text('SCRIPT_NPC_0_6522ADC4', clan_name), { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') })
            if yes_or_no == 1 then
                clan = me:clan()
                if clan == nil then
                    found:dialog(npc, text('SCRIPT_NPC_0_B2B6F37F'))
                    return
                end

                local error = clan:join(me, found:name())
                if error ~= nil then
                    found:dialog(npc, error)
                else
                    found:dialog(npc, text('SCRIPT_NPC_0_73ADA041', clan_name))
                    me:dialog(npc, text('SCRIPT_NPC_0_91E28E5D', found:name()))
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_0_CC3817E3', found:name()))
            end
        elseif selected == 4 then
            local clan = me:clan()
            if clan == nil then
                me:dialog(npc, text('SCRIPT_NPC_0_B2B6F37F'))
                return
            end

            local error = clan:leave(me)
            if error ~= nil then
                me:dialog(npc, error)
            else
                me:dialog(npc, text('SCRIPT_NPC_0_5EDD751B'))
            end
        elseif selected == 5 then
            local name = me:input(npc, text('SCRIPT_NPC_0_A110CB60'))
            clan = me:clan()
            if clan == nil then
                me:dialog(npc, text('SCRIPT_NPC_0_B2B6F37F'))
                return
            end

            local error = clan:kick(me, name)
            if error ~= nil then
                me:dialog(npc, error)
            else
                me:dialog(npc, text('SCRIPT_NPC_0_25959BBE'))
            end
        elseif selected == 6 then
            clan = me:clan()
            if clan == nil then
                me:dialog(npc, text('SCRIPT_NPC_0_B2B6F37F'))
                return
            end

            local name = me:input(npc, text('SCRIPT_NPC_0_A110CB60'))
            local role = tonumber(me:input(npc, text('SCRIPT_NPC_0_607A0B39')))
            if role == nil then
                me:dialog(npc, text('SCRIPT_NPC_0_D1ED44E1'))
                return
            end
            local error = clan:change_role(me, name, role)
            if error ~= nil then
                me:dialog(npc, error)
            else
                me:dialog(npc, text('SCRIPT_NPC_0_2F1E2F18'))
            end
        elseif selected == 7 then
            local message = me:input(npc, text('SCRIPT_NPC_0_8A0C65F9'))
            clan = me:clan()
            if clan == nil then
                found:dialog(npc, text('SCRIPT_NPC_0_B2B6F37F'))
                return
            end

            local error = clan:message(message)
            if error ~= nil then
                me:dialog(npc, error)
            end
        else
        end
    end
end

local function sample_whisper(me, npc)
    local name = me:input(npc, text('SCRIPT_NPC_0_837DA36E'))
    local message = me:input(npc, text('SCRIPT_NPC_0_7758681B'))

    local error = me:whisper(name, message)
    if error ~= nil then
        me:dialog(npc, error)
    else
        me:dialog(npc, text('SCRIPT_NPC_0_23B64411'))
    end
end

local function sample_send_mail(me, npc)
    local name = me:input(npc, text('SCRIPT_NPC_0_D60EC0C9'))
    local title = me:input(npc, text('SCRIPT_NPC_0_078B3A1B'))
    local contents = me:input(npc, text('SCRIPT_NPC_0_8A0C65F9'))

    local error = me:send_mail(name, title, contents)
    if error ~= nil then
        me:dialog(npc, error)
    else
        me:dialog(npc, text('SCRIPT_NPC_0_23B64411'))
    end
end

local function sample_map(me, npc)
    local name = me:input(npc, text('SCRIPT_NPC_0_DC98C65F'))
    local error = me:map(name, { locale = locale() })
    if error ~= nil then
        me:dialog(npc, error)
    end
end

local function sample_cc(me, npc)
    local selected = me:menu(npc, text('SCRIPT_NPC_0_08109E41'),
        { text('SCRIPT_NPC_0_7D32B0C4'), text('SCRIPT_NPC_0_B62F0A9A'), text('SCRIPT_NPC_0_0C11CA5E'), text('SCRIPT_NPC_0_58B257CB') })
    if selected == nil then
        return
    end

    local current = me:cc()
    local cc = CROWD_CONTROL.NONE
    if selected == 1 then
        cc = CROWD_CONTROL.DIRECTION
    elseif selected == 2 then
        cc = CROWD_CONTROL.SIGHT
    elseif selected == 3 then
        cc = CROWD_CONTROL.CHAT
    elseif selected == 4 then
        cc = CROWD_CONTROL.HEAR
    end

    if (current & cc) == cc then
        me:cc(current & ~cc)
    else
        me:cc(current | cc)
    end
end

local function sample_quest(me, npc)
    local q = me:quest(quest.QUEST_NAKRANG_HUNT)
    if q == nil then
        if me:level() < 10 then
            me:dialog(npc, text('MESSAGE_EQUIPMENT_LEVEL_INSUFFICIENT'))
            return
        end

        q = me:start_quest(quest.QUEST_NAKRANG_HUNT)
        if q == nil then
            me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'))
            return
        end
        q:param('다람쥐')
        me:dialog(npc, text('SCRIPT_NPC_0_5FE70BB2', id2mob(1):name()))
        return
    end

    if q:completed() then
        me:dialog(npc, text('SCRIPT_NPC_0_560A557D'))
        return
    end

    local step = q:step()
    if step == 0 then
        local progress = q:progress()
        local goal = 1
        if progress >= goal then
            q:inc_step(1)
            q:param('토끼')
            me:dialog(npc, text('SCRIPT_NPC_0_71A35A69'))
        else
            me:dialog(npc, text('SCRIPT_NPC_0_FC2125F2', progress, goal, id2mob(1):name()))
        end
    elseif step == 1 then
        local progress = q:progress()
        local goal = 2
        if progress >= goal then
            q:inc_step(1)
            q:param('삽사리')
            me:dialog(npc, text('SCRIPT_NPC_0_EAE29F2D', id2mob(4):name()))
        else
            me:dialog(npc, text('SCRIPT_NPC_0_3633DBEB', progress, goal))
        end
    elseif step == 2 then
        local progress = q:progress()
        local goal = 3
        if progress >= goal then
            if not me:reward('quest1.step.3') then
                me:dialog(npc, text('SCRIPT_NPC_0_0DC0E57B'))
                return
            end

            q:complete()
            me:dialog(npc, text('SCRIPT_NPC_0_2C2BD832'))
        else
            me:dialog(npc, text('SCRIPT_NPC_0_FC2125F2', progress, goal, id2mob(4):name()))
        end
    end
end

local function sample_menu(me, npc)
    local selected = me:menu(npc, text('SCRIPT_NPC_0_B4DE106F'), { 'group', 'clan', 'whisper', 'send_mail', 'map', 'cc', 'q' })
    if selected == nil then
        return
    end
    if selected == 1 then
        return sample_group(me, npc)
    end
    if selected == 2 then
        return sample_clan(me, npc)
    end
    if selected == 3 then
        return sample_whisper(me, npc)
    end
    if selected == 4 then
        return sample_send_mail(me, npc)
    end
    if selected == 5 then
        return sample_map(me, npc)
    end
    if selected == 6 then
        return sample_cc(me, npc)
    end
    if selected == 7 then
        return sample_quest(me, npc)
    end
end

return {
    on_click = function(me, npc)
        main(me, npc)
    end,

    on_birthday = function(me, npc)
        local button = nil
        ::NPC_0_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_0_31131878'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_0_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_0_DE595186'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_0_0002
        end

        ::NPC_0_0004::
        button = me:dialog(npc, text('SCRIPT_NPC_0_E270BB10'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_0_0003
        end

        ::NPC_0_0005::
        button = me:dialog(npc, text('SCRIPT_NPC_0_49442CC6'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_0_0004
        end

        ::NPC_0_0006::
        button = me:dialog(npc, text('SCRIPT_NPC_0_57490C8C'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_0_0005
        end

        ::NPC_0_0007::
        button = me:dialog(npc, text('SCRIPT_NPC_0_B607D5DC'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_0_0006
        end

        ::NPC_0_0008::
        local birthday = me:input(npc, text('SCRIPT_NPC_0_3D511B79'),
            { top = text('SCRIPT_NPC_0_260C3E57'), bottom = text('SCRIPT_LIB_NPC_D6951045'), maxlen = 6, prev = true })
        if birthday == DIALOG_RESULT.QUIT then
            return
        end
        if birthday == DIALOG_RESULT.PREV then
            goto NPC_0_0007
        end

        if string.match(birthday, '^%d%d%d%d%d%d$') == nil or birthday == '000000' then
            button = me:dialog(npc, text('SCRIPT_NPC_0_33C6F845'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_0_0008
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_0_47419924', birthday), { text('MESSAGE_YES'), text('MESSAGE_NO') },
            { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_0_0008
        end

        if sel == 1 then
            me:birthday(tonumber(birthday))
            return
        end

        goto NPC_0_0008
    end
}
