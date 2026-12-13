-- npc: 일본통신사
local enum = require('lib.enum')
local NEED_ITEMS = {
    ["황도톨"] = 1,
    ["적도톨"] = 1,
    ["연녹도톨"] = 1,
    ["녹도톨"] = 1,
    ["청도톨"] = 1,
    ["회도톨"] = 1,
    ["갈도톨"] = 1,
    ["연갈도톨"] = 1,
    ["연자도톨"] = 1,
    ["자도톨"] = 1,
    ["연청도톨"] = 1,
    ["황금도톨"] = 1,
    ["황왕도톨"] = 1,
    ["적왕도톨"] = 1,
    ["연녹왕도톨"] = 1,
    ["녹왕도톨"] = 1,
    ["청왕도톨"] = 1,
    ["회왕도톨"] = 1,
    ["갈왕도톨"] = 1,
    ["연갈왕도톨"] = 1,
    ["연자왕도톨"] = 1,
    ["자왕도톨"] = 1,
    ["연청왕도톨"] = 1,
    ["황금왕도톨"] = 1,
}
local REWARD_NAME = "칠지도"

return {
    on_click = function(me, npc)
        local d = me:dialog(npc, text('SCRIPT_NPC_366_21D56B9B', id2npc(366):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_366_055C6C09', id2item(221):name()),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        local sel, btn = me:list(npc, text('SCRIPT_NPC_366_E02AD267'), { text('SCRIPT_NPC_366_62E689FA'), text('SCRIPT_NPC_366_14DD2FB0') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_366_957402A1'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end

        local code = me:exchange({ ['item'] = NEED_ITEMS },
            { ['item'] = { [REWARD_NAME] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_366_0783A9A4'), { prev = false, next = false })
            return
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_366_3887CF32', id2item(221):name()), { prev = false, next = false })
            return
        end

        d = me:dialog(npc, text('SCRIPT_NPC_366_965577FA'), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_366_ADB15CD1', id2item(221):name()),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_366_865B8AF0'), { prev = false, next = false })
    end
}
