-- npc: 백리향
local quest = require('lib.quest')
local enum = require('lib.enum')
local festival = require('lib.festival')

local function run_songpyeon_request(me, npc, q)
    local btn = me:dialog(npc, text('SCRIPT_NPC_363_4B33BB24'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_363_C67115F2'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_363_8E50C7B6'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_363_E43A612D'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if q == nil then
        q = me:start_quest(quest.QUEST_BAEKRIHYANG)
        if q == nil then
            return
        end
    end
    if q and not q:completed() then
        if q:step() < 1 then
            q:progress(0)
        end
        q:step(1)
        festival.stamp_lunar_year(q)
    end
end

local function run_weeding_handin(me, npc, q)
    if q == nil or q:step() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_352_CBCAF0FF'), { prev = false, next = false })
        return
    end
    if q:progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_352_CBCAF0FF'), { prev = false, next = false })
        return
    end
    if q:completed() then
        me:dialog(npc, text('SCRIPT_NPC_363_B3FF9CC9'), { prev = false, next = false })
        return
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_363_01CF9089'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_363_1987D8E4'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_363_C1D114FC'), { prev = false, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local r = math.random(1, 10)
    local items
    if r <= 4 then
        items = { ["호두"] = 1, ["깨"] = 1, ["쌀가루"] = 1 }
    elseif r <= 8 then
        items = { ["밤"] = 1, ["깨"] = 1, ["쌀가루"] = 1 }
    else
        items = { ["식용호박"] = 1, ["깨"] = 1, ["쌀가루"] = 1 }
    end
    if me:mkitem(items) == nil then
        me:dialog(npc, text('SCRIPT_NPC_363_E1537FED'), { prev = false, next = false })
        return
    end
    q:progress(0)
    q:complete()
    festival.mark_completed_year(q)
end

local function run_chuseok(me, npc)
    local q = quest.get_annual(me, quest.QUEST_BAEKRIHYANG)
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_363_5CFB7ED8'), {
        text('SCRIPT_NPC_363_90C5AEDD'),
        text('SCRIPT_NPC_363_715AC63D')
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == nil then
        return
    end

    if sel == 1 then
        run_songpyeon_request(me, npc, q)
    else
        run_weeding_handin(me, npc, q)
    end
end

local function explain_yudu(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_363_B5A79A33'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc,
        text('SCRIPT_NPC_363_CAE1FD6A', text('MAP_NAME_1763'), id2item(21002):name()),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_363_BAF22375', id2item(21002):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_363_2AC6F6D2', text('MAP_NAME_10954')), { prev = false, next = false })
end

local function make_yudumyeon(me, npc)
    if not me:has_items("벼", 1) or not me:has_items("콩", 1) or not me:has_items("피", 1) or not me:has_items("조", 1) then
        me:dialog(npc, text('SCRIPT_NPC_363_E922228E', text('MAP_NAME_1763')), { prev = false, next = false })
        return
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_363_DE17C491', id2item(21002):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local code = me:exchange({ ['item'] = { ["벼"] = 1, ["콩"] = 1, ["피"] = 1, ["조"] = 1 } },
        { ['item'] = { ["유두면"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_363_E922228E', text('MAP_NAME_1763')), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_363_1AE7A49E', id2item(21002):name()), { prev = false, next = false })
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_363_BAF22375', id2item(21002):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_363_2AC6F6D2', text('MAP_NAME_10954')), { prev = false, next = false })
end

local function run_yudu(me, npc)
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_194_FF3AFDB8'), {
        text('SCRIPT_NPC_363_2D343AA3'),
        text('SCRIPT_NPC_363_73DBB23B', id2item(21002):name()),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == nil then
        return
    end

    if sel == 1 then
        explain_yudu(me, npc)
    else
        make_yudumyeon(me, npc)
    end
end

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_363_85FACB52', id2npc(363):name()), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if festival.is('유두') then
            run_yudu(me, npc)
        elseif festival.is('추석') then
            run_chuseok(me, npc)
        end
    end
}
