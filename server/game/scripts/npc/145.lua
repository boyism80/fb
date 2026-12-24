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
                text('SCRIPT_NPC_145_31E12D3E', id2mob(443):name(), id2mob(444):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_145_0001
            end
            ::NPC_145_0011::
            sel, btn = me:list(npc, text('SCRIPT_NPC_145_F5E491A8', id2item(10038):name()),
                { text('SCRIPT_NPC_145_DC3116A7'), text('SCRIPT_NPC_145_61C7F70F') }, { prev = false })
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
            me:dialog(npc, text('SCRIPT_NPC_145_3F9B8F37'), { prev = false, next = false, wide = true })
            return
        end

        local sel, btn = me:list(npc, text('SCRIPT_NPC_145_E3E901B6', id2item(10038):name()), { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel ~= 1 then
            return
        end

        local item = me:item(ITEM_GOOSE_EGG)
        local count = (item ~= nil) and item:count() or 0
        if count == 0 then
            me:dialog(npc, text('SCRIPT_NPC_145_E5E11316', id2item(10038):name()), { prev = false, next = false })
            return
        end

        local pay = MONEY_PER_EGG * count
        local code = me:exchange({ ['item'] = { [ITEM_GOOSE_EGG] = count } },
            { ['money'] = pay }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_145_E5E11316', id2item(10038):name()), { prev = false, next = false })
            return
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_145_FACB10C9'), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_145_BE73A29F', count, pay, id2item(10038):name()), { prev = false, next = false })
    end
}
