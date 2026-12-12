-- npc: 설원조합사1
local enum = require('lib.enum')
local REWARD_NAME = "눈꽃얼음"
local NEED = { ["얼음결정"] = 50, ["설인의뼈"] = 1 }

local function do_craft(me, npc)
    local code = me:exchange({ ['item'] = NEED },
        { ['item'] = { [REWARD_NAME] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_438_DD91F555'), { prev = false, next = false })
        return false
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_438_07306496'), { prev = false, next = false })
        return false
    end
    return true
end

return {
    on_click = function(me, npc)
        local sel, btn = me:list(npc, text('SCRIPT_NPC_438_39D8211A', REWARD_NAME),
            { "만들어 주세요.", "아니요. 다음에..." }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_434_F72F97C7'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end

        local d = me:dialog(npc, text('SCRIPT_NPC_438_77D59286'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_438_244324B7'),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_438_CD455BD1', REWARD_NAME),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        sel, btn = me:list(npc, text('SCRIPT_NPC_438_8410B8E6'), { text('SCRIPT_NPC_438_8D6969FD'), text('SCRIPT_NPC_438_4FA47FAE') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_434_F72F97C7'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end

        d = me:dialog(npc, text('SCRIPT_NPC_438_AAAC678B'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_438_35142CB1'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_438_345E666C'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_438_6C7DB834'), { prev = false, next = false })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        if not do_craft(me, npc) then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_438_DCC894CB', REWARD_NAME), { prev = false, next = false })
    end
}
