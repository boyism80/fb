-- npc: 영문스님
local enum = require('lib.enum')
local festival = require('lib.festival')

return {
    on_click = function(me, npc)
        ::NPC_365_0001::
        local btn = me:dialog(npc, text('SCRIPT_NPC_365_3ED3C72B'), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if not festival.is('석가탄신일') then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_365_83E3789F'), {
            text('SCRIPT_NPC_365_6EA190C8'),
            text('SCRIPT_NPC_365_DF1DFC43'),
            text('SCRIPT_NPC_365_466302DC'),
        }, { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_365_0001
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            btn = me:dialog(npc, text('SCRIPT_NPC_365_C9F423A5'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc,
                text('SCRIPT_NPC_365_3174880D'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_365_57305B08', id2item(12433):name()),
                { prev = false, next = false })
            return
        end

        if sel == 2 then
            btn = me:dialog(npc, text('SCRIPT_NPC_365_0F39BAEA', id2item(12433):name(), text('MAP_NAME_10955')),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_365_B152FE8F'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_365_167943EE', id2item(12433):name()), { prev = false, next = false })
            return
        end

        if sel == 3 then
            btn = me:dialog(npc, text('SCRIPT_NPC_365_D56F98E4', id2item(12433):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            local remain = festival.pheasant_kill_penalty_remaining(me)
            if remain > 0 then
                btn = me:dialog(npc, text('SCRIPT_NPC_365_A5212639'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_365_2D9B0565'), { prev = false, next = false })
                return
            end

            local code = me:exchange({ ['item'] = { ["색비단"] = 1, ["꿩의깃털"] = 1 } },
                { ['item'] = { ["연등"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_365_382277B2', id2item(20087):name(), id2item(12433):name()), { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_365_421A1C4F'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_365_BAC1A46B'), { prev = false, next = false })
        end
    end
}
