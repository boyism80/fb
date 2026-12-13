-- npc: 마동참가신청
local quest = require('lib.quest')
local CLASS_OPTIONS = { "검신", "패왕", "마신", "신선" }
local CLASS_LABELS = {
    ["검신"] = text('SCRIPT_NPC_550_8280270E'),
    ["패왕"] = text('SCRIPT_NPC_550_77B0A8C9'),
    ["마신"] = text('SCRIPT_NPC_550_9C4A4B62'),
    ["신선"] = text('SCRIPT_NPC_550_8EA94DD0'),
}
local SCHEDULE_OPTIONS = {
    { label = text('SCRIPT_NPC_550_8D33F839'), value = "18/25" },
    { label = text('SCRIPT_NPC_550_8FA710C4'), value = "18/26" },
    { label = text('SCRIPT_NPC_550_6C05E89F'), value = "19/25" },
    { label = text('SCRIPT_NPC_550_11E8DD18'), value = "19/26" },
}

local function parse_param(p)
    if p == nil or p == "" then
        return "", "", ""
    end
    local a, b, c = p:match("^([^|]*)|([^|]*)|(.*)$")
    return a or "", b or "", c or ""
end

local function build_param(class_name, partner, schedule)
    return (class_name or "") .. "|" .. (partner or "") .. "|" .. (schedule or "")
end

local function run_form(me, npc, class_name, partner, schedule)
    local class_display = (class_name == "" and "" or CLASS_LABELS[class_name] or class_name)
    local partner_display = (partner == "" and "" or partner)
    local schedule_display = (schedule == "" and "" or schedule)

    local labels = {
        text('SCRIPT_NPC_550_7563F52E', class_display),
        text('SCRIPT_NPC_550_4A9613B0', partner_display),
        text('SCRIPT_NPC_550_FA3D7E72', schedule_display),
        text('SCRIPT_NPC_550_749C9EBF'),
    }
    local sel, btn = me:list(npc,
        text('SCRIPT_NPC_550_CEA6DD88'), labels,
        { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == nil then
        return
    end

    if sel == 1 then
        local class_options = {}
        for i, name in ipairs(CLASS_OPTIONS) do
            class_options[i] = CLASS_LABELS[name]
        end
        local sub, sub_btn = me:list(npc, text('SCRIPT_NPC_550_B29BF9FE'), class_options,
            { prev = false })
        if sub_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sub ~= nil and sub >= 1 and sub <= #CLASS_OPTIONS then
            class_name = CLASS_OPTIONS[sub]
        end
        local q = me:quest(quest.QUEST_MADONG_APPLY)
        if q == nil then
            q = me:start_quest(quest.QUEST_MADONG_APPLY)
        end
        if q then
            q:param(build_param(class_name, partner, schedule))
        end
        run_form(me, npc, class_name, partner, schedule)
        return
    end

    if sel == 2 then
        local raw = me:input(npc, text('SCRIPT_NPC_550_ED90C6FA'),
            { top = text('SCRIPT_NPC_550_54716F87'), bottom = text('SCRIPT_LIB_NPC_D6951045'), maxlen = 20, prev = false })
        if raw == DIALOG_RESULT.QUIT then
            return
        end
        if type(raw) == "string" and raw ~= "" then
            partner = raw
        end
        local q = me:quest(quest.QUEST_MADONG_APPLY)
        if q == nil then
            q = me:start_quest(quest.QUEST_MADONG_APPLY)
        end
        if q then
            q:param(build_param(class_name, partner, schedule))
        end
        run_form(me, npc, class_name, partner, schedule)
        return
    end

    if sel == 3 then
        local sched_labels = {}
        for i = 1, #SCHEDULE_OPTIONS do
            sched_labels[i] = SCHEDULE_OPTIONS[i].label
        end
        local sub, sub_btn = me:list(npc, text('SCRIPT_NPC_550_DB32C1A8'), sched_labels, { prev = false })
        if sub_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sub ~= nil and sub >= 1 and sub <= #SCHEDULE_OPTIONS then
            schedule = SCHEDULE_OPTIONS[sub].value
        end
        local q = me:quest(quest.QUEST_MADONG_APPLY)
        if q == nil then
            q = me:start_quest(quest.QUEST_MADONG_APPLY)
        end
        if q then
            q:param(build_param(class_name, partner, schedule))
        end
        run_form(me, npc, class_name, partner, schedule)
        return
    end

    if sel == 4 then
        if class_name == "" or partner == "" or schedule == "" then
            if me:dialog(npc, text('SCRIPT_NPC_550_1D0299D1'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            run_form(me, npc, class_name, partner, schedule)
            return
        end
        local confirm, confirm_btn = me:list(npc, text('SCRIPT_NPC_550_E0DE7022'), { text('SCRIPT_NPC_550_619A6E87'), text('SCRIPT_NPC_550_11102D9C') }, { prev = false })
        if confirm_btn == DIALOG_RESULT.QUIT then
            return
        end
        if confirm ~= 1 then
            run_form(me, npc, class_name, partner, schedule)
            return
        end
        local q = me:quest(quest.QUEST_MADONG_APPLY)
        if q == nil then
            q = me:start_quest(quest.QUEST_MADONG_APPLY)
            if q == nil then
                me:dialog(npc, text('SCRIPT_NPC_550_B476ADD1'), { prev = false, next = false })
                return
            end
        end
        if q then
            q:step(1)
            q:param(build_param(class_name, partner, schedule))
        end
        me:dialog(npc, text('SCRIPT_NPC_550_A07D09F6'), { prev = false, next = false })
        return
    end
end

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_MADONG_APPLY)
        if q ~= nil and q:step() == 1 then
            local class_name, partner, schedule = parse_param(q:param())
            me:dialog(npc, text('SCRIPT_NPC_550_0BA5AE7B', CLASS_LABELS[class_name] or class_name, partner, schedule),
                { prev = false, next = false })
            return
        end

        if me:promotion() < 3 then
            me:dialog(npc, text('SCRIPT_NPC_550_6C08F527'), { prev = false, next = false })
            return
        end

        local d = me:dialog(npc, text('SCRIPT_NPC_550_B1997437'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_550_B965D13E'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_550_A085B18C'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_550_0280C718'),
            { prev = false, next = false })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        local class_name, partner, schedule = "", "", ""
        if q ~= nil then
            class_name, partner, schedule = parse_param(q:param())
        end
        run_form(me, npc, class_name, partner, schedule)
    end
}
