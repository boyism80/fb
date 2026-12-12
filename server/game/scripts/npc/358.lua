-- npc: 백남신
local festival = require('lib.festival')
local enum = require('lib.enum')
local quest = require('lib.quest')

local function run_seotdal(me, npc)
    local q = quest.get_annual(me, quest.QUEST_SEOTDAL_GIFTS)
    if q == nil or q:step() < 1 or q:completed() then
        return false
    end

    local w, d, b = festival.seotdal_flags(q)
    if b == 1 or me:has_items('설화의이슬', 1) then
        me:dialog(npc, text('SCRIPT_NPC_358_76EA2292'), { prev = false, next = false })
        return true
    end

    if not me:has_items('말린생선', 1) then
        return false
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_358_71203E9E'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_358_05CBFF4F'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_358_1B56DC80'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end

    local code = me:exchange({ ['item'] = { ['말린생선'] = 1 } },
        { ['item'] = { ['설화의이슬'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_358_3070523D'), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_358_135CC4C9'), { prev = false, next = false })
        return true
    end

    festival.set_seotdal_flags(q, w, d, 1)
    return true
end

local function run_jungyang(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_358_B46F3723'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_358_7FC55AAB'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_358_1D865126'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_358_E14F8FDD'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_358_0CAE8C59'), { prev = false, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    if not me:has_items('국화', 1) then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_358_5FD84EF2'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_358_DA9981C3'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local code = me:exchange({ ['item'] = { ['국화'] = 1 } },
        { ['item'] = { ['국화주'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_358_0A6BF36B'), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_358_DAC1FDEF'), { prev = false, next = false })
        return
    end

    me:dialog(npc, text('SCRIPT_NPC_358_0DC9884C'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_358_C541BAF2'), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if festival.is('섣달') then
            if run_seotdal(me, npc) then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_358_A64C5BD0'), { prev = false, next = false })
            return
        end

        if festival.is('중양절') then
            run_jungyang(me, npc)
            return
        end

        local t = datetime()
        local month = (t and t.month) and t.month or 1
        if month < 1 or month > 12 then
            month = 1
        end
        me:dialog(npc, text('SCRIPT_NPC_358_B3844D29', tostring(month)), { prev = false, next = false })
    end
}
