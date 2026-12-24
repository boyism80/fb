-- npc: 우가풍
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_600 = 14
local REQUIRED_ITEM = { ['어머니의호롱불'] = 1 }
local REWARD_600 = '수정해골'

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_WOOGAPUNG)
        local btn

        if q == nil then
            ::NPC_193_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_193_79474257'), { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_193_0002::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_193_24559169', id2mob(603):name()),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_193_0001
            end
            ::NPC_193_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_193_49739C36', text('MAP_NAME_976')),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_193_0002
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_193_8D79B7AA'),
                { text('SCRIPT_NPC_193_8CB0D80A'), text('SCRIPT_NPC_193_DEB356DA') }, { prev = false, wide = true })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_193_9DEFCD61'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            q = me:start_quest(quest.QUEST_WOOGAPUNG)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(ACHIEVEMENT_600, text('SCRIPT_NPC_193_96C2C521', id2npc(193):name()), 7, 1)
            ::NPC_193_0005::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_193_F62D5974'),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_193_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_193_FA0D3835'), { prev = true, next = false, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_193_0005
            end
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_193_D888DA22', me:name()), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step == 1 then
            local code = me:exchange({ ['item'] = REQUIRED_ITEM },
                { ['item'] = { [REWARD_600] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_193_91296150'),
                    { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', name2item(REWARD_600):name()),
                    { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(ACHIEVEMENT_600, text('SCRIPT_NPC_193_EEB39D03', text('MAP_NAME_976')), 7, 1)
            ::NPC_193_0007::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_193_A1B11E59'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_193_0008::
            btn = me:dialog(npc, text('SCRIPT_NPC_193_9C6B1A92', text('MAP_NAME_976'), text('MAP_NAME_976')),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_193_0007
            end
            ::NPC_193_0009::
            btn = me:dialog(npc, text('SCRIPT_NPC_193_695280D5'), { prev = true, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_193_0008
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_193_D888DA22', me:name()), { prev = false, next = false })
    end
}
