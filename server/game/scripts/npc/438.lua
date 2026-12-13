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
        me:dialog(npc, text('SCRIPT_NPC_438_B75D700B', id2item(10733):name()), { prev = false, next = false })
        return false
    end
    return true
end

return {
    on_click = function(me, npc)
        local sel, btn = me:list(npc, text('SCRIPT_NPC_438_E7DB9EAC', name2item(REWARD_NAME):name(), id2item(10734):name()),
            { text('SCRIPT_NPC_438_88CF80A9'), text('SCRIPT_NPC_438_0CEE416A') }, { prev = false })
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
        d = me:dialog(npc, text('SCRIPT_NPC_438_77358E1B', id2item(10734):name(), id2item(10733):name()),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_438_F1FE66BE', name2item(REWARD_NAME):name(), id2item(10734):name()),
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

        d = me:dialog(npc, text('SCRIPT_NPC_438_30C61294', id2item(10734):name()), { prev = false, next = true })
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
        me:dialog(npc, text('SCRIPT_NPC_438_DCC894CB', name2item(REWARD_NAME):name()), { prev = false, next = false })
    end
}
