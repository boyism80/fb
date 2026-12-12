-- npc: 아도
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_BEGINNER_PATH)
        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_446_67F0CF4E'), { prev = false, next = false })
            return
        end
        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_447_D41C12ED'), { prev = false, next = false })
            return
        end
        local step = q:step()
        if step < 7 then
            me:dialog(npc, text('SCRIPT_NPC_446_67F0CF4E'), { prev = false, next = false })
            return
        end

        if step == 7 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_447_E9EFEBFB'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_447_2C55762D'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_447_7815DBCD'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, me:name() .. "님의 체력을 절반으로 깎을테니, 제가 드린 아이템 [웅담]을 사용하여 보세요.",
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_447_69D7E269'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem("웅담", 2) == nil then
                me:dialog(npc, text('SCRIPT_NPC_447_682A9FC3'), { prev = false, next = false })
                return
            end
            q:step(8)
            me:dialog(npc, text('SCRIPT_NPC_447_8960D388'), { prev = false, next = false })
            return
        end

        if step == 8 then
            local full_hp = (me:hp() and me:maxhp() and me:hp() >= me:maxhp())
            if not full_hp then
                local btn = me:dialog(npc, text('SCRIPT_NPC_447_A15B5A9A'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_447_D11440E5'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_447_F2597E68'), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_447_A2255DE6'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_447_11193A39'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_447_D94BE92B'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_447_6E9663E2'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem("동동주", 1) == nil or me:mkitem("막걸리", 1) == nil then
                me:dialog(npc, text('SCRIPT_ITEM_1_3CB4E680'), { prev = false, next = false })
                return
            end
            q:step(9)
            me:dialog(npc, text('SCRIPT_NPC_447_106C963E'), { prev = false, next = false })
            return
        end

        if step == 9 then
            if me:has_items("탁주", 1) then
                local btn = me:dialog(npc, text('SCRIPT_NPC_447_85C703B4'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_447_1F0571BF'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:reward({ ['exp'] = 600, ['item'] = { ["노란비서"] = 21, ["직업의길비서"] = 1 } }) then
                    me:dialog(npc, text('SCRIPT_NPC_447_0FDAB2E5'), { prev = false, next = false })
                    return
                end
                q:step(10)
                local map = id2map(11004)
                if map then
                    me:map(map, math.random(14, 16), math.random(14, 16))
                end
                return
            end
            if not me:has_items("동동주", 1) or not me:has_items("막걸리", 1) then
                local btn = me:dialog(npc, text('SCRIPT_NPC_447_14CDE572'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_447_F7531633'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local code = me:exchange({ ['item'] = { ["도토리"] = 50 } },
                    { ['item'] = { ["동동주"] = 1, ["막걸리"] = 1 } }
                )
                if code == enum.exchange_result.OK then
                    me:dialog(npc, text('SCRIPT_NPC_447_FA657F8B'), { prev = false, next = false })
                elseif code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_447_54F665FF'), { prev = false, next = false })
                elseif code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_447_71351913'), { prev = false, next = false })
                end
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_447_1198A65B'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_447_DB5A6563'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_447_AE3E8BE1'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_447_FF930B26'), { prev = false, next = false })
        end
    end
}
