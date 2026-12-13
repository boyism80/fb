-- npc: 백나연
local quest = require('lib.quest')
local festival = require('lib.festival')

-- Achievement title from yeondailyy screenshot: 김장철에 김치를 담가보자
local ACHIEVEMENT_KIMJANG = 563
local FERMENT_SEC = 2 * 86400

-- Menu order (1-based) matches deposit/pickup lists.
-- Param: {year}:ferment|{id}:{ready_ts}|{id}:{ready_ts}|...
-- Legacy single-slot `{year}:ferment|{ready_ts}` migrates to 파김치 (id 4).
local KIMCHI_MENU = {
    "배추김치",
    "총각김치",
    "동치미",
    "파김치",
    "열무김치",
}
local KIMCHI_LABELS = {}
for i, name in ipairs(KIMCHI_MENU) do
    KIMCHI_LABELS[i] = name2item(name):name()
end

-- Entries without materials are not depositable yet (pickup works once slotted).
local KIMCHI = {
    [1] = {
        name = "배추김치",
        item = "배추김치",
        -- TODO(2026-음력10월 / 김장절): materials + material_dialog
    },
    [2] = {
        name = "총각김치",
        item = "총각김치",
        -- TODO(2026-음력10월 / 김장절): materials + material_dialog
    },
    [3] = {
        name = "동치미",
        item = "동치미",
        -- TODO(2026-음력10월 / 김장절): materials + material_dialog
    },
    [4] = {
        name = "파김치",
        item = "파김치",
        materials = { ["파"] = 1, ["고춧가루"] = 1, ["액젓"] = 1, ["마늘"] = 1, ["소금"] = 1 },
        material_dialog = text('SCRIPT_NPC_354_66ADD43F', id2item(60070):name()),
    },
    [5] = {
        name = "열무김치",
        item = "열무김치",
        -- TODO(2026-음력10월 / 김장절): materials + material_dialog
    },
}

local function parse_ferment_slots(q)
    local slots = {}
    if q == nil then
        return slots
    end

    local body = string.match(festival.payload(q), '^ferment|(.*)$')
    if body == nil or body == '' then
        return slots
    end

    -- Legacy: one timestamp, no type id → 파김치
    if not string.find(body, ':', 1, true) then
        local ts = tonumber(body)
        if ts ~= nil then
            slots[4] = ts
        end
        return slots
    end

    for id, ts in string.gmatch(body, '(%d+):(%d+)') do
        slots[tonumber(id)] = tonumber(ts)
    end
    return slots
end

local function write_ferment_slots(q, slots)
    local ids = {}
    for id in pairs(slots) do
        ids[#ids + 1] = id
    end
    table.sort(ids)

    if #ids == 0 then
        festival.save_payload(q, '')
        return
    end

    local parts = {}
    for i = 1, #ids do
        local id = ids[i]
        parts[i] = string.format('%d:%d', id, slots[id])
    end
    festival.save_payload(q, 'ferment|' .. table.concat(parts, '|'))
end

local function set_ferment_slot(q, kimchi_id, ready_ts)
    local slots = parse_ferment_slots(q)
    slots[kimchi_id] = ready_ts
    write_ferment_slots(q, slots)
end

local function clear_ferment_slot(q, kimchi_id)
    local slots = parse_ferment_slots(q)
    slots[kimchi_id] = nil
    write_ferment_slots(q, slots)
end

local function has_all_materials(me, materials)
    for name, count in pairs(materials) do
        if not me:has_items(name, count) then
            return false
        end
    end
    return true
end

local function run_junghwa(me, npc)
    if not festival.is('중화절') then
        return false
    end

    local q = quest.get_annual(me, quest.QUEST_BAEK_MONGYEON)
    if q == nil or q:step() < 1 then
        return false
    end

    if me:has_items("깨진김장독", 1) then
        return false
    end

    local button = me:dialog(npc, text('SCRIPT_NPC_354_AB2EE079'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return true
    end
    button = me:dialog(npc, text('SCRIPT_NPC_354_69B8159B'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return true
    end
    if me:mkitem("깨진김장독", 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', id2item(12426):name()), { prev = false, next = false })
    end
    return true
end

local function run_pickup(me, npc, q)
    local btn = me:dialog(npc, text('SCRIPT_NPC_354_F7183DD9'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_354_955A4161'), KIMCHI_LABELS, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel == nil then
        return
    end

    local kimchi = KIMCHI[sel]
    if kimchi == nil then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_354_1F8E9298', name2item(kimchi.name):name()), { prev = false, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local slots = parse_ferment_slots(q)
    local ready = slots[sel]
    if ready == nil then
        return
    end

    if now() < ready then
        me:dialog(npc, text('SCRIPT_NPC_354_CEAE193F', name2item(kimchi.name):name()), { prev = false, next = false })
        return
    end

    if me:mkitem(kimchi.item, 1) == nil then
        return
    end

    clear_ferment_slot(q, sel)
    me:push_achievement(ACHIEVEMENT_KIMJANG, text('SCRIPT_NPC_354_F3489076'), 7, 1)
    local btn = me:dialog(npc, text('SCRIPT_NPC_354_4AC86666'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    -- Post-pickup tip from yeondailyy screenshot (not in Desktop/김장철 set).
    me:dialog(npc, text('SCRIPT_NPC_354_27022CC8', text('MAP_NAME_10935')), { prev = false, next = false })
end

-- TODO(2026-음력10월 / 김장절): lore options 1–2 full NPC pages not fully transcribed here.
local function run_deposit(me, npc, q)
    local btn = me:dialog(npc, text('SCRIPT_NPC_354_5B9183F1'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_354_0FD3F4B6'), KIMCHI_LABELS, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel == nil then
        return
    end

    local kimchi = KIMCHI[sel]
    if kimchi == nil or kimchi.materials == nil then
        -- TODO(2026-음력10월 / 김장절): other kimchi types
        return
    end

    local slots = parse_ferment_slots(q)
    if slots[sel] ~= nil then
        me:dialog(npc, text('SCRIPT_NPC_354_F165E920', name2item(kimchi.name):name()), { prev = false, next = false })
        return
    end

    btn = me:dialog(npc, kimchi.material_dialog, { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local confirm, confirm_btn = me:list(npc, text('SCRIPT_NPC_354_706D16F3'), {
        text('SCRIPT_NPC_354_4274E679'),
        text('SCRIPT_NPC_354_893C65D3'),
    }, { prev = false })
    if confirm_btn == DIALOG_RESULT.QUIT or confirm == nil then
        return
    end

    if confirm ~= 1 then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_354_D501F80D'), { prev = false, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    if not has_all_materials(me, kimchi.materials) then
        return
    end

    if not me:rmitem(kimchi.materials, ITEM_DELETE_TYPE.GIVE) then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_354_9B1DCA99', name2item(kimchi.name):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_354_C2B2668A'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_354_CEAE193F', name2item(kimchi.name):name()),
        { prev = false, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    set_ferment_slot(q, sel, now() + FERMENT_SEC)
end

return {
    on_click = function(me, npc)
        if not festival.is('김장') and not festival.is('중화절') then
            return
        end

        if festival.is('김장') then
            local button = me:dialog(npc, text('SCRIPT_NPC_354_2F462816'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            local q = quest.get_annual(me, quest.QUEST_KIMJANG)
            if q == nil then
                q = me:start_quest(quest.QUEST_KIMJANG)
                if q ~= nil then
                    festival.stamp_lunar_year(q)
                end
            end
            if q == nil then
                return
            end

            local menu_sel, menu_btn = me:list(npc, text('SCRIPT_NPC_354_6FEAE164'), {
                text('SCRIPT_NPC_354_EEAB8622'),
                text('SCRIPT_NPC_354_65846844'),
                text('SCRIPT_NPC_354_5871F4D7'),
                text('SCRIPT_NPC_354_E194F08A'),
            }, { prev = false })
            if menu_btn == DIALOG_RESULT.QUIT or menu_sel == nil then
                return
            end

            if menu_sel == 1 or menu_sel == 2 then
                -- TODO: lore pages not fully transcribed yet
                return
            elseif menu_sel == 3 then
                run_deposit(me, npc, q)
                return
            elseif menu_sel == 4 then
                run_pickup(me, npc, q)
                return
            end
            return
        end

        local button = me:dialog(npc, text('SCRIPT_NPC_354_85FACB52', id2npc(354):name()), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if run_junghwa(me, npc) then
            return
        end
    end
}
