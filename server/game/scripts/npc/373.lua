-- npc: 소림사술장수
local enum = require('lib.enum')
local OPTIONS = {
    { item = "동동주", cost = 200 },
    { item = "팔십세주", cost = 4000 },
    { item = "백세주", cost = 10000 },
}

return {
    on_click = function(me, npc)
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_373_38730E46'), {
            text('SCRIPT_NPC_373_C7B04E54'),
            text('SCRIPT_NPC_373_0DAFB786'),
            text('SCRIPT_NPC_373_59148958'),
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
        me:dialog(npc, text('SCRIPT_NPC_154_C2EBD8C9'), { prev = false, next = false })
    end
}
