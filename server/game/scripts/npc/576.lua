-- npc: 토로라비
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        if property("goldarcon") ~= 36 then
            me:dialog(npc, text('SCRIPT_NPC_576_B79137DC'), { prev = false, next = false })
            return
        end

        local golden_acorn_name = id2item(9117):name()
        local btn = me:dialog(npc, text('SCRIPT_NPC_576_924F971C', golden_acorn_name, id2npc(576):name(), id2npc(336):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_576_5B56B636', golden_acorn_name, id2item(9119):name(), id2item(9118):name()), {
            text('SCRIPT_NPC_576_9107DF51', golden_acorn_name, id2item(9118):name()),
            text('SCRIPT_NPC_576_7BB74A40', golden_acorn_name, id2item(9119):name()),
            text('SCRIPT_NPC_576_9B46F5A0'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 1 then
            local code = me:exchange({ ['item'] = { ["황금도토리"] = 1 } },
                { ['item'] = { ["일반교환권"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_576_27211E4E', golden_acorn_name, golden_acorn_name), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_576_F790317A', id2item(9118):name()), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_576_C76FAB9E', golden_acorn_name, id2item(9118):name()), { prev = false, next = false })
            return
        end

        if sel == 2 then
            local code = me:exchange({ ['item'] = { ["황금도토리"] = 6 } },
                { ['item'] = { ["특별교환권"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_576_27211E4E', golden_acorn_name, golden_acorn_name), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_576_F790317A', id2item(9119):name()), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_576_C76FAB9E', golden_acorn_name, id2item(9119):name()), { prev = false, next = false })
            return
        end

        if sel == 3 then
            me:dialog(npc, text('SCRIPT_NPC_576_2FBD356D'), { prev = false, next = false })
        end
    end
}
