-- npc: 북천좌상
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JINHWANG)
        if q == nil then
            return
        end

        local step = q:step()

        if step == 1 then
            ::NPC_541_0000::
            local button = me:dialog(npc, text('SCRIPT_NPC_541_6C66656B'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_541_0001::
            button = me:dialog(npc, text('SCRIPT_NPC_541_573910CC'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_541_0000
            end

            local map = id2map(53127)
            if map then
                me:map(map, { math.random(2, 3), 5 })
            end
            return
        end

        if step ~= 9 then
            return
        end

        local code = me:exchange({ ['item'] = { ["진랑검"] = 1, ["혈황검"] = 1 } },
            { ['item'] = { ["강철손목보호대"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            if not me:has_items("진랑검", 1) or not me:has_items("혈황검", 1) then
                me:dialog(npc, text('SCRIPT_NPC_541_604A0193', id2item(12417):name(), id2item(12418):name()),
                    { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_541_3DDC882B', id2item(12417):name(), id2item(12418):name()), { prev = false, next = false })
            end
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_368_8D36395C'), { prev = false, next = false })
            return
        end

        q:step(10)

        local button
        ::NPC_541_0010::
        button = me:dialog(npc, text('SCRIPT_NPC_541_0F6FDDC8'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_541_0011::
        button = me:dialog(npc, text('SCRIPT_NPC_541_409A4680'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_541_0010
        end

        ::NPC_541_0012::
        button = me:dialog(npc, text('SCRIPT_NPC_541_426E7E48'), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_541_0011
        end
    end
}
