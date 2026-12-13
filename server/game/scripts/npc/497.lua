-- npc: 바람돌이
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        if not require('lib.festival').is('설날') then
            me:dialog(npc, "......", { prev = false, next = false })
            return
        end

        local button = me:dialog(npc, text('SCRIPT_NPC_497_F49EB53F'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_497_51E566CF', text('MAP_NAME_10932'), id2item(20196):name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_497_93CB767F'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local t = datetime()
        if t.month ~= 2 or t.day < 4 or t.day > 6 then
            me:dialog(npc, text('SCRIPT_NPC_497_B3855FDB'), { prev = false, next = false })
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_497_3D4E0B13'), {
            text('SCRIPT_NPC_497_C8D61969'),
            text('SCRIPT_NPC_497_ED090072')
        }, { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            return
        end
        if sel == nil then
            return
        end

        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_497_E891452E', id2item(20196):name()), { prev = false, next = false })
            return
        end

        local cost = { ['item'] = { ["하늘개비"] = 1, ["초록개비"] = 1, ["연두개비"] = 1, ["파랑개비"] = 1, ["분홍개비"] = 1 } }
        local r = math.random(1, 100)
        local reward_name
        if r <= 5 then
            reward_name = (math.random(1, 2) == 1) and "얼음개비" or "눈꽃개비"
        elseif r < 25 then
            reward_name = (math.random(1, 2) == 1) and "노랑개비" or "빨강개비"
        else
            local names = { "보라개비", "진청개비", "진녹개비" }
            reward_name = names[math.random(1, 3)]
        end
        local reward = { ['item'] = { [reward_name] = 1 } }
        local code = me:exchange(cost, reward)
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_497_42EBE26D'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_497_E89AA39F'), { prev = false, next = false })
            return
        end
    end
}
