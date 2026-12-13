-- npc: 백수인
local quest = require('lib.quest')
local enum = require('lib.enum')
local festival = require('lib.festival')

local function run_junghwa(me, npc)
    local q = quest.get_annual(me, quest.QUEST_BAEK_MONGYEON)
    if q == nil or q:step() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end
    if me:has_items("연", 1) then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end

    local button = me:dialog(npc, text('SCRIPT_NPC_548_EDA6E098', text('MAP_NAME_10932')),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_548_297A916D'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_548_8298C54F'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_548_CD47090E'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if me:mkitem("연", 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', text('SCRIPT_NPC_548_58E57CB6')), { prev = false, next = false })
    end
end

local function run_dongji(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_548_C21EC13D'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_548_CA253188'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_548_7DB2B50F'), {
        text('SCRIPT_NPC_548_AC95FF74'),
        text('SCRIPT_NPC_548_CB16437D'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel == nil then
        return
    end

    if sel == 1 then
        btn = me:dialog(npc, text('SCRIPT_NPC_548_C42A7A25'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_548_327F1CE2'), { prev = false, next = false })
        return
    end

    if sel == 2 then
        btn = me:dialog(npc, text('SCRIPT_NPC_548_FCFFD323'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_548_83400A9B', text('MAP_NAME_10941')), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if not me:has_items("팥", 1) then
            return
        end

        btn = me:dialog(npc, text('SCRIPT_NPC_548_750AB1CE'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_548_D8AAD654'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, "...", { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, "... ...", { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, "... ... ...", { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_548_058F4ACD'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_548_1CB03E48'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_548_4D9BDD06'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_548_86C45725'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local code = me:exchange({ ['item'] = { ["팥"] = 1 } },
            { ['item'] = { ["팥죽"] = 2 } }
        )
        if code == enum.exchange_result.LACK_COST then
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_548_9DE3B390'), { prev = false, next = false })
            return
        end
        me:message(text('SCRIPT_NPC_548_71765CBD'), MESSAGE_TYPE.STATE)
    end
end

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_548_85FACB52', id2npc(548):name()), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if festival.is('동지') then
            run_dongji(me, npc)
        elseif festival.is('중화절') then
            run_junghwa(me, npc)
        else
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        end
    end
}
