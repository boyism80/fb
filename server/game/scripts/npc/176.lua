-- npc: 소림사승려
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_MARTIAL)
        local btn

        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_176_45F6AD5A'), { prev = false, next = false })
            return
        end
        if q:step() >= 3 then
            me:dialog(npc, text('SCRIPT_NPC_176_45F6AD5A'), { prev = false, next = false })
            return
        end
        if q:step() == 0 then
            me:dialog(npc, text('SCRIPT_NPC_176_45F6AD5A'), { prev = false, next = false })
            return
        end

        if q:step() == 1 then
            ::NPC_176_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_176_38DF6D44'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_176_0BCD2707'), { text('SCRIPT_NPC_176_5C523AA2', text('MAP_NAME_12187')), text('SCRIPT_NPC_176_6391AFFC') },
                { prev = false })
            if sel == nil then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_176_A98EC3C7'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            ::NPC_176_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_176_CA15F96E', text('MAP_NAME_12187'), text('MAP_NAME_12187')),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_176_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_176_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_176_4500A3AC', text('MAP_NAME_12187')),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_176_0010
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_176_0012::
            btn = me:dialog(npc, text('SCRIPT_NPC_176_E48E824E'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_176_0011
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel2 = me:list(npc, text('SCRIPT_NPC_176_5DB70053'), { text('SCRIPT_NPC_176_6E91B836'), text('SCRIPT_NPC_176_41CF2E2D') }, { prev = false })
            if sel2 == nil then
                return
            end
            if sel2 == 1 then
                ::NPC_176_0020::
                btn = me:dialog(npc, text('SCRIPT_NPC_176_1B0EB409', text('MAP_NAME_12187')),
                    { prev = true, next = true })
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_176_0012
                end
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_176_0021::
                btn = me:dialog(npc, text('SCRIPT_NPC_176_F2F82794'), { prev = true, next = false })
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_176_0020
                end
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                return
            end
            if sel2 ~= 2 then
                return
            end
            ::NPC_176_0030::
            btn = me:dialog(npc, text('SCRIPT_NPC_176_2C2769C7'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_176_0012
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_176_0031::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_176_7C2F856B'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_176_0030
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel3 = me:list(npc, text('SCRIPT_NPC_176_7FE9E310'), { text('SCRIPT_NPC_176_D6641260'), text('SCRIPT_NPC_176_755E21FC') },
                { prev = false })
            if sel3 == nil then
                return
            end
            if sel3 == 2 then
                me:dialog(npc, text('SCRIPT_NPC_176_CB3A3AA9'), { prev = false, next = false })
                return
            end
            if sel3 ~= 1 then
                return
            end
            q:step(2)
            me:push_achievement(26, text('SCRIPT_NPC_176_46948906', id2npc(176):name()), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_176_08A85141'), { prev = false, next = false })
            return
        end

        if me:spell('백열장') then
            q:step(3)
            me:push_achievement(26, text('SCRIPT_NPC_176_5560AFFB', text('MAP_NAME_12187')), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_176_4BF9FB5B', id2npc(175):name()), { prev = false, next = false })
            return
        end

        if not me:has_items('고구려비단', 1) then
            me:dialog(npc, text('SCRIPT_NPC_176_AB1C100A', id2item(20086):name()), { prev = false, next = false })
            return
        end
        ::NPC_176_0040::
        btn = me:dialog(npc, text('SCRIPT_NPC_176_ABF0A36A'), { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_176_0041::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_176_D701DAB6'),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_176_0040
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_176_0042::
        btn = me:dialog(npc, text('SCRIPT_NPC_176_B12E4429'), { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_176_0041
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { ['고구려비단'] = 1 } }, { ['spell'] = { '백열장' } }, { delete_type = ITEM_DELETE_TYPE.GIVE })
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false, wide = true })
            return
        elseif code == enum.exchange_result.LACK_COST then
            return
        end
        q:step(3)
        me:push_achievement(26, text('SCRIPT_NPC_176_5560AFFB', text('MAP_NAME_12187')), 7, 1)
    end
}
