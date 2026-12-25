-- npc: 게이바주인
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local bikini_name = id2item(2917):name()
        local exchanges = {
            { need = 30, item = "트렁크", msg = text('SCRIPT_NPC_342_F13BC4E5', id2item(2918):name()) },
            { need = 50, item = "비키니", msg = text('SCRIPT_NPC_342_FB4A0644', bikini_name, bikini_name) },
            { need = 80, item = "채찍", msg = text('SCRIPT_NPC_342_48DA517A') },
            { need = 10, item = "완전한사랑", msg = text('SCRIPT_NPC_342_3FB2645C') },
        }
        local insufficient_msg = text('SCRIPT_NPC_342_98604DF7')

        ::NPC_342_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_342_D326B314'), {
            text('SCRIPT_NPC_342_48BEE26D', id2item(2918):name()),
            text('SCRIPT_NPC_342_DC3256A4', bikini_name),
            text('SCRIPT_NPC_342_A5AA43C2'),
            text('SCRIPT_NPC_342_DF3FE2EF'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil or sel < 1 or sel > 4 then
            return
        end

        local ex = exchanges[sel]
        local code = me:exchange({ ['item'] = { ["사랑의증표"] = ex.need } },
            { ['item'] = { [ex.item] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            if me:dialog(npc, insufficient_msg, { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_342_0000
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            if me:dialog(npc, text('SCRIPT_NPC_342_4EB32E8F'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_342_0000
        end

        if me:dialog(npc, ex.msg, { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end
        goto NPC_342_0000
    end
}
