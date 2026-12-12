-- npc: 간수장
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_308_0FFAE2DD'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_308_8A68695F'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local rewards = { "곰방대", "작약주", "신작약주" }
        local given
        for _, item_name in ipairs(rewards) do
            if math.random(1, 10) <= 2 then
                given = item_name
                break
            end
        end
        local reward = given and { ['item'] = { [given] = 1 } } or nil
        local code = me:exchange({ ['money'] = 250000 },
            reward
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, me:name() .. "놈아 장사 하루이틀 해 보냐, 일단 돈 이십오만전을 주면 생각해 보겠다.", { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_308_67E6DA2E'), { prev = false, next = false })
            return
        end
        if reward ~= nil then
            me:dialog(npc, text('SCRIPT_NPC_308_4E46FF94'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_308_7CA8FFED'), { prev = false, next = false })
        end
    end
}
