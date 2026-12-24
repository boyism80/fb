-- npc: 마석주
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_MOUNTAIN_GOD = 41
local ITEM_FABRIC = '산신의비단'
local ITEM_NEEDLE = '산신의바늘'
local SPELL_MAP = '산신의보물지도'

local CLOTH_ITEMS = {
    '산신의천수', '산신의정화', '산신의인풍', '산신의비설',
    '산신의수령', '산신의정령', '산신의인령', '산신의비령',
}

local CLOTH_CLASS = {
    text('PROMOTION_NAME_WARRIOR_0'),
    text('PROMOTION_NAME_ROGUE_0'),
    text('PROMOTION_NAME_MAGE_0'),
    text('PROMOTION_NAME_POET_0'),
    text('PROMOTION_NAME_WARRIOR_0'),
    text('PROMOTION_NAME_ROGUE_0'),
    text('PROMOTION_NAME_MAGE_0'),
    text('PROMOTION_NAME_POET_0') }
local CLOTH_GENDER = {
    text('SCRIPT_NPC_138_A29C7FB4'),
    text('SCRIPT_NPC_138_A29C7FB4'),
    text('SCRIPT_NPC_138_A29C7FB4'),
    text('SCRIPT_NPC_138_A29C7FB4'),
    text('SCRIPT_NPC_138_E75D4BA8'),
    text('SCRIPT_NPC_138_E75D4BA8'),
    text('SCRIPT_NPC_138_E75D4BA8'),
    text('SCRIPT_NPC_138_E75D4BA8') }

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_MOUNTAIN_GOD)

        if q ~= nil and q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_138_73434064'), { prev = false, next = false })
            return
        end

        if q == nil then
            ::NPC_138_0001::
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_138_0C3C14C8', text('MAP_NAME_976')),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_138_0010::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_138_7B3CFB5F', text('MAP_NAME_976')),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0001
            end
            ::NPC_138_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_138_C71A1A4C'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0010
            end
            ::NPC_138_0012::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_138_50516D67', text('MAP_NAME_976')),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0011
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_138_E2BD02EB'), { text('SCRIPT_NPC_138_5A853F21'),
                text('SCRIPT_NPC_138_6C13ADBF') }, { prev = false, wide = true })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel ~= 1 then
                return
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_MOUNTAIN_GOD)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                    return
                end
            end
            q:step(1)
            me:push_achievement(ACHIEVEMENT_MOUNTAIN_GOD, text('SCRIPT_NPC_138_DF2B33B5'), 7, 25)
            me:dialog(npc, text('SCRIPT_NPC_138_BA17CBBA'), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step == 1 then
            if not me:has_items('산신의보물지도', 1) then
                me:dialog(npc,
                    text('SCRIPT_NPC_138_0B97FA18'),
                    { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_138_69244473'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q:step(2)
            return
        end

        if step == 2 then
            if not me:has_items(ITEM_FABRIC, 1) then
                me:dialog(npc, text('SCRIPT_NPC_138_00CEBAAB'), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_138_177902E4', id2item(20157):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_138_7E0E7BAD'), { text('SCRIPT_NPC_138_9DEE8AA7'),
                text('SCRIPT_NPC_138_D0023B61') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel ~= 1 then
                return
            end
            ::NPC_138_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_138_80683DF5'), { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_138_0021::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_138_24BE472D'),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0020
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if not me:rmitem(ITEM_FABRIC, 1, ITEM_DELETE_TYPE.GIVE) then
                return
            end
            q:step(3)
            me:push_achievement(ACHIEVEMENT_MOUNTAIN_GOD, text('SCRIPT_NPC_138_66CB594D', id2item(10135):name(), id2npc(138):name()), 7, 25)
            return
        end

        if step == 3 then
            if not me:has_items(ITEM_NEEDLE, 1) then
                me:dialog(npc, text('SCRIPT_NPC_138_F5A599C2', id2item(10135):name()), { prev = false, next = false, wide = true })
                return
            end
            ::NPC_138_0030::
            local btn = me:dialog(npc, text('SCRIPT_NPC_138_628B6546'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_138_0031::
            btn = me:dialog(npc, text('SCRIPT_NPC_138_8D9A19F3'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0030
            end
            ::NPC_138_0032::
            btn = me:dialog(npc, text('SCRIPT_NPC_138_E7D42515'), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0031
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_138_0BE5E5D3'), {
                text('SCRIPT_NPC_138_97A18AB6', id2item(741):name()),
                text('SCRIPT_NPC_138_97A18AB6', id2item(737):name()),
                text('SCRIPT_NPC_138_74B993E1', id2item(743):name()),
                text('SCRIPT_NPC_138_74B993E1', id2item(739):name()),
                text('SCRIPT_NPC_138_74B993E1', id2item(742):name()),
                text('SCRIPT_NPC_138_74B993E1', id2item(738):name()),
                text('SCRIPT_NPC_138_74B993E1', id2item(744):name()),
                text('SCRIPT_NPC_138_74B993E1', id2item(740):name()) }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel < 1 or sel > 8 then
                return
            end
            local item_name = CLOTH_ITEMS[sel]
            local class_name = CLOTH_CLASS[sel]
            local gender = CLOTH_GENDER[sel]
            ::NPC_138_0040::
            btn = me:dialog(npc, text('SCRIPT_NPC_138_A751664A', name2item(item_name):name(), gender, class_name),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_138_0041::
            btn = me:dialog(npc, text('SCRIPT_NPC_138_D0E6C598'), { prev = false, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0040
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = { [ITEM_NEEDLE] = 1 } },
                { ['item'] = { [item_name] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_138_F5A599C2', id2item(10135):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', name2item(item_name):name()),
                    { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(ACHIEVEMENT_MOUNTAIN_GOD, text('SCRIPT_NPC_138_07499852'), 6, 25)
            me:dialog(npc, text('SCRIPT_NPC_138_45834C6B'), { prev = false, next = false })
            return
        end
    end
}
