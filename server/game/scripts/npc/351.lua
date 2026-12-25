-- npc: 촌장
local enum = require('lib.enum')

local ACHIEVEMENT_SESIHELMET = 564

local FIXED_MATERIALS = {
    '중화절부적',
    '버들피리',
    '연등',
    '비녀',
    '유두면',
    '올게심니',
    '약신의물병',
    '고사반',
    '고약',
    '복조리',
}

local function pick_seolbim(me)
    if me:has_items('남자설빔', 1) then
        return '남자설빔'
    end
    if me:has_items('여자설빔', 1) then
        return '여자설빔'
    end
    return nil
end

local function pick_chilseok(me)
    if me:has_items('견우의피리', 1) then
        return '견우의피리'
    end
    if me:has_items('직녀의바늘', 1) then
        return '직녀의바늘'
    end
    return nil
end

local function missing_materials(me)
    local missing = {}
    if pick_seolbim(me) == nil then
        missing[#missing + 1] = text('SCRIPT_NPC_351_ED440A16')
    end
    for i = 1, #FIXED_MATERIALS do
        local name = FIXED_MATERIALS[i]
        if not me:has_items(name, 1) then
            missing[#missing + 1] = name2item(name):name()
        end
    end
    if pick_chilseok(me) == nil then
        missing[#missing + 1] = text('SCRIPT_NPC_351_D38DD6BE', id2item(12440):name(), id2item(12441):name())
    end
    return missing
end

local function run_helmet_craft(me, npc)
    local missing = missing_materials(me)
    if #missing > 0 then
        local btn = me:dialog(npc, text('SCRIPT_NPC_351_B7ECBEA7', id2item(1378):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_351_A94A1B76', table.concat(missing, ', ')), { prev = false, next = false })
        return
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_351_A8F10F4F', id2item(1378):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local seolbim = pick_seolbim(me)
    local chilseok = pick_chilseok(me)
    if seolbim == nil or chilseok == nil then
        me:dialog(npc, text('SCRIPT_NPC_351_63F35CA0'), { prev = false, next = false })
        return
    end

    local cost = {
        [seolbim] = 1,
        [chilseok] = 1,
    }
    for i = 1, #FIXED_MATERIALS do
        cost[FIXED_MATERIALS[i]] = 1
    end

    local code = me:exchange({ ['item'] = cost },
        { ['item'] = { ['세시투구'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_351_63F35CA0'), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_351_B58696A7', id2item(1378):name()), { prev = false, next = false })
        return
    end

    me:push_achievement(ACHIEVEMENT_SESIHELMET, text('SCRIPT_NPC_351_48AD6CBB', id2item(1378):name()), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_351_E3187F94', id2item(1378):name()), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_351_04D71C00', text('MAP_NAME_10932')), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_351_07CDA7DE'), {
            text('SCRIPT_NPC_351_D6B4E31E', id2item(1378):name()),
            text('SCRIPT_NPC_351_634020AE'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel == nil then
            return
        end

        if sel == 1 then
            run_helmet_craft(me, npc)
        else
            me:dialog(npc, text('SCRIPT_NPC_351_F4843E17', text('MAP_NAME_10932')), { prev = false, next = false })
        end
    end
}
