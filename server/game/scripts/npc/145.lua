-- npc: 말단선원
local quest = require('lib.quest')
local enum = require('lib.enum')

local ITEM_GOOSE_EGG = '기러기알'
local MONEY_PER_EGG = 200

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_GOOSE_EGG)

        if q == nil or q:step() < 1 then
            ::NPC_145_0001::
            local sel, btn = me:list(npc, text('SCRIPT_NPC_145_2F0923B0'), { text('SCRIPT_NPC_145_C45ED1B9'), text('SCRIPT_NPC_145_335D64D5') },
                { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel ~= 1 then
                return
            end
            ::NPC_145_0010::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_145_D34E1334'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_145_0001
            end
            ::NPC_145_0011::
            sel, btn = me:list(npc, text('SCRIPT_NPC_145_7A387FE4'),
                { '흠. 그거라면.. 제가 그놈들을 해치우고 되찾아 드리지요.', '어쩔 수 없죠 뭐..' }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_145_0010
            end
            if sel ~= 1 then
                return
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_GOOSE_EGG)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                    return
                end
            end
            q:step(1)
            me:dialog(npc, text('SCRIPT_NPC_145_3F9B8F37'), { prev = false, next = false })
            return
        end

        local sel, btn = me:list(npc, text('SCRIPT_NPC_145_F3D6397B'), { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel ~= 1 then
            return
        end

        local item = me:item(ITEM_GOOSE_EGG)
        local count = (item ~= nil) and item:count() or 0
        if count == 0 then
            me:dialog(npc, text('SCRIPT_NPC_145_306D741F'), { prev = false, next = false })
            return
        end

        local pay = MONEY_PER_EGG * count
        local code = me:exchange({ ['item'] = { [ITEM_GOOSE_EGG] = count } },
            { ['money'] = pay }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_145_306D741F'), { prev = false, next = false })
            return
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_145_FACB10C9'), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_145_D61D35C1', count, pay), { prev = false, next = false })
    end
}
