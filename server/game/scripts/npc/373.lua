-- npc: 소림사술장수
local enum = require('lib.enum')
local OPTIONS = {
    { item = "동동주", cost = 200 },
    { item = "팔십세주", cost = 4000 },
    { item = "백세주", cost = 10000 },
}

return {
    on_click = function(me, npc)
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_373_BF0E5FE9', text('MAP_NAME_12187')), {
            text('SCRIPT_NPC_373_66DC5402', id2item(2200):name()),
            text('SCRIPT_NPC_373_8C919F85', id2item(2203):name()),
            text('SCRIPT_NPC_373_449B6C52', id2item(2204):name()),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 3 then
            return
        end

        local opt = OPTIONS[sel]
        local code = me:exchange({ ['money'] = opt.cost },
            { ['item'] = { [opt.item] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_154_457E2654'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_373_7E4AFAEF'), { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_154_78378111'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_154_A80EC2E8', text('MAP_NAME_12187')), { prev = false, next = false })
    end
}
