-- npc: 산타클로스
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local sel, btn = me:pursuit(npc, "안녕하세요. 어떻게 오셨나요?", { '홍성초를 가져왔어요.', '산타양말' })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 1 then
            local d = me:dialog(npc, text('SCRIPT_NPC_458_FC8FB433'), { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sub, sub_btn = me:list(npc, text('SCRIPT_NPC_458_5620C094'), { text('SCRIPT_NPC_458_ED3AB8AA'), text('SCRIPT_NPC_458_FA8AE33A') }, { prev = false })
            if sub_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sub == 1 then
                local code = me:exchange({ ['item'] = { ["홍성초"] = 1 } },
                    { ['item'] = { ["빨간양말"] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_458_8D6D941A'), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_458_CFE89F9F'), { prev = false, next = false })
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_458_96810FF2'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_458_79A5CC3C'), { prev = false, next = false })
            end
            return
        end

        if sel == 2 then
            local d = me:dialog(npc, text('SCRIPT_NPC_458_AE7223B1'),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sub, sub_btn = me:list(npc, text('SCRIPT_NPC_458_5620C094'), {
                text('SCRIPT_NPC_458_7B5C44E0'),
                text('SCRIPT_NPC_458_4E923700'),
            }, { prev = false })
            if sub_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sub == nil then
                return
            end
            local need = (sub == 1) and 100 or 200
            local reward_name = (sub == 1) and "산타모자" or "산타클로스옷"
            local code = me:exchange({ ['item'] = { ["빨간양말"] = need } },
                { ['item'] = { [reward_name] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_458_6D7B034A'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_458_7C4C0C7A', reward_name), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_458_902636EC'), { prev = false, next = false })
        end
    end
}
