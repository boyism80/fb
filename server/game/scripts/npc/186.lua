-- npc: 천선도사

local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_ALCOHOLIC_DRINK)
        local btn

        if q ~= nil and q:step() == 3 then
            if me:has_items('청심사주', 1) then
                ::NPC_186_0001::
                btn = me:dialog(npc, text('SCRIPT_NPC_186_04571AC8'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_186_0002::
                btn = me:dialog(npc,
                    '정말 오랫만에 보는 술이군! 고맙네. 이 술을 다 마셔버리지 않고 가져다 준 정직한 자네에게 선물을 주고 싶군. 요즘은 자네같은 사람도 드물다네. 내 고대금속조각\'음을 하나 주지. 어딘가에 쓸모가 있을게야..',
                    { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_186_0001
                end
                local code = me:exchange({ ['item'] = { ['청심사주'] = 1 } },
                    { ['item'] = { ["고대금속조각'음"] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_186_B55D357B'), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_113_73BF16CB', text('SCRIPT_NPC_186_807A54CB')),
                        { prev = false, next = false })
                    return
                end
                q:step(4)
                me:push_achievement(40, text('SCRIPT_NPC_186_79767CE8'), 7, 20)
                return
            end
        end

        me:dialog(npc, text('SCRIPT_NPC_186_531BD62C'), { prev = false, next = false })
    end
}
