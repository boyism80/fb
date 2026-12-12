-- npc: 토로라비
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        if property("goldarcon") ~= 36 then
            me:dialog(npc, text('SCRIPT_NPC_576_B79137DC'), { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_576_9A5D7530'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_576_86AF7C43'), {
            text('SCRIPT_NPC_576_2A7CE324'),
            text('SCRIPT_NPC_576_BB99DD92'),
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
                me:dialog(npc, text('SCRIPT_NPC_576_C9BD51F6'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_576_3557F118'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_576_EEB5C86A'), { prev = false, next = false })
            return
        end

        if sel == 2 then
            local code = me:exchange({ ['item'] = { ["황금도토리"] = 6 } },
                { ['item'] = { ["특별교환권"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_576_C9BD51F6'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_576_6C7DAD8E'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_576_AAF3C8E4'), { prev = false, next = false })
            return
        end

        if sel == 3 then
            me:dialog(npc, text('SCRIPT_NPC_576_2FBD356D'), { prev = false, next = false })
        end
    end
}
