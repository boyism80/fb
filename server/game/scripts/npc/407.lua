-- npc: 흉노장로
local enum = require('lib.enum')
local POTION_PREFIXES = { "적", "황", "청", "녹" }

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_407_FCF5E46D'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_407_48F86663'), {
            text('SCRIPT_NPC_407_CA181E90'),
            text('SCRIPT_NPC_407_B764D663'),
            text('SCRIPT_NPC_407_310542C4'),
            text('SCRIPT_NPC_407_EFF2DAB8'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 4 then
            return
        end

        local prefix = POTION_PREFIXES[sel]
        local button_str = prefix .. "호박단추"
        local reward_name = prefix .. "비약(소)"

        button = me:dialog(npc, text('SCRIPT_NPC_407_E46AFAC3', name2item(reward_name):name(), name2item(name2item(button_str):name()):name()), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_407_2404A304', id2item(243):name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_407_21D0ECBF', name2item(name2item(button_str):name()):name(), name2item(reward_name):name(), id2item(243):name()), {
            text('SCRIPT_NPC_407_E945989A'),
            text('SCRIPT_NPC_407_7F876440'),
        }, { prev = false })
        if list_btn2 == DIALOG_RESULT.QUIT then
            return
        end

        if sel2 == 2 then
            me:dialog(npc, text('SCRIPT_NPC_407_54EF820A'), { prev = false, next = false })
            return
        end

        local code = me:exchange({ ['item'] = { [button_str] = 2, ["검정깃발"] = 1 } },
            { ['item'] = { [reward_name] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            if not me:has_items(button_str, 2) then
                me:dialog(npc, text('SCRIPT_NPC_407_9CBD2494', name2item(button_str):name()), { prev = false, next = false })
            elseif not me:has_items("검정깃발", 1) then
                me:dialog(npc, text('SCRIPT_NPC_407_1117AE59', id2item(243):name()), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_407_EE7AA45E', name2item(button_str):name(), id2item(243):name()), { prev = false, next = false })
            end
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_368_8D36395C'), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_407_D34C8304', reward_name), { prev = false, next = false })
    end
}
