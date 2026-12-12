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

local CLOTH_CLASS = { '전사', '도적', '주술사', '도사', '전사', '도적', '주술사', '도사' }
local CLOTH_GENDER = { '남자', '남자', '남자', '남자', '여자', '여자', '여자', '여자' }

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
                '안녕하세요~ 도삭산 800층까지 오시다니.. 수고 많으셨겠습니다.\n\n800층 까지도 물론 힘들게 오셨겠지만, 801층 부터는 완전히 다른 세계가 펼쳐진답니다.',
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_138_0010::
            btn = me:dialog(npc,
                '가보시면 아시리라 생각합니다만, 원래부터 도삭산에 살고 있던 \'산신\'이라는 인간도 동물도 아닌 생물이 살고 있지요.\n\n신선수행을 하던 인간이 산신이 되었다는 얘기가 있는데, 사실인지는 알 수 없지요..',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0001
            end
            ::NPC_138_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_138_C71A1A4C'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0010
            end
            ::NPC_138_0012::
            btn = me:dialog(npc,
                '도삭산 801층 이후에는 책장들이 있는 곳이 있는데, 그중 어딘가 한군데에서 제가 보물지도를 본적이 있습니다. 아마 산신들의 귀중품을 숨겨놓은 곳을 표시해둔 것 같은데, 그때 도망치느라 가져오질 못했습니다.',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_138_0011
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_138_E2BD02EB'), { text('SCRIPT_NPC_138_5A853F21'), text('SCRIPT_NPC_138_6C13ADBF') }, { prev = false })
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
            local btn = me:dialog(npc, text('SCRIPT_NPC_138_B6E65F99'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_138_7E0E7BAD'), { text('SCRIPT_NPC_138_9DEE8AA7'), text('SCRIPT_NPC_138_D0023B61') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel ~= 1 then
                return
            end
            ::NPC_138_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_138_80683DF5'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_138_0021::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_138_24BE472D'),
                { prev = false, next = true })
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
            me:push_achievement(ACHIEVEMENT_MOUNTAIN_GOD, text('SCRIPT_NPC_138_9F57282D'), 7, 25)
            return
        end

        if step == 3 then
            if not me:has_items(ITEM_NEEDLE, 1) then
                me:dialog(npc, text('SCRIPT_NPC_138_BEA6B26A'), { prev = false, next = false })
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
                text('SCRIPT_NPC_138_946C997A'),
                text('SCRIPT_NPC_138_532A01FA'),
                text('SCRIPT_NPC_138_1088A1FF'),
                text('SCRIPT_NPC_138_D05FF52E'),
                text('SCRIPT_NPC_138_BC095BD2'),
                text('SCRIPT_NPC_138_2C628DB4'),
                text('SCRIPT_NPC_138_D62160F0'),
                '산신의비령을 만들어주십시오' }, { prev = false })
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
            btn = me:dialog(npc, text('SCRIPT_NPC_138_A751664A', item_name, gender, class_name),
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
                me:dialog(npc, text('SCRIPT_NPC_138_BEA6B26A'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', item_name),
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
