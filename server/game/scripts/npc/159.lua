-- npc: 장돌뱅이
local quest = require('lib.quest')
local enum = require('lib.enum')
local npc_lib = require('lib.npc')

local ACHIEVEMENT_RABBIT_CATCH = 20
local ITEM_NEURAEJINDO = '뇌진도'

local function run_cidequest_jangdol(me, npc)
    local q = me:quest(quest.QUEST_CIDEQUEST)
    if q == nil or q:step() ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_159_85C658C8'), { prev = false, next = false })
        return
    end
    local pn = (q and q:progress()) or 0
    if pn == 2 then
        me:dialog(npc, text('SCRIPT_NPC_159_677ABEDB'), { prev = false, next = false })
        return
    end
    local thunder_blade_name = id2item(54):name()
    if pn == 1 and me:has_items(ITEM_NEURAEJINDO, 1) then
        local btn = me:dialog(npc, text('SCRIPT_NPC_159_13CE6915', thunder_blade_name), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if not me:rmitem(ITEM_NEURAEJINDO, 1, ITEM_DELETE_TYPE.GIVE) then
            return
        end
        q:progress(2)
        me:dialog(npc, text('SCRIPT_NPC_159_F3B51235', id2item(36):name()), { prev = false, next = false })
        return
    end
    local list_1, b1 = me:list(npc, text('SCRIPT_NPC_159_A93329DF'), { text('SCRIPT_NPC_159_13DE506D') }, { prev = false })
    if b1 == DIALOG_RESULT.QUIT then
        return
    end
    if list_1 ~= 1 then
        return
    end
    local list_2, b2 = me:list(npc, text('SCRIPT_NPC_159_6035E319'), { text('SCRIPT_NPC_159_B935357E') }, { prev = false })
    if b2 == DIALOG_RESULT.QUIT or list_2 ~= 1 then
        return
    end
    local list_3, b3 = me:list(npc, text('SCRIPT_NPC_159_E415A162'), { "..." }, { prev = false })
    if b3 == DIALOG_RESULT.QUIT or list_3 ~= 1 then
        return
    end
    local list_4, b4 = me:list(npc, text('SCRIPT_NPC_159_A0F8BF04', thunder_blade_name), { text('SCRIPT_NPC_159_EF989D90'), text('SCRIPT_NPC_159_E799D653', thunder_blade_name) },
        { prev = false })
    if b4 == DIALOG_RESULT.QUIT then
        return
    end
    local btn5 = me:dialog(npc, text('SCRIPT_NPC_159_C911F97D'), { prev = false, next = true })
    if btn5 == DIALOG_RESULT.QUIT then
        return
    end
    q:progress(1)
end

return {
    on_click = function(me, npc)
        local main_sel, main_btn = me:pursuit(npc, text('SCRIPT_NPC_159_4F604C01'), {
            npc_lib.label_buy(),
            npc_lib.label_sell(),
            text('SCRIPT_NPC_144_83842B9D'),
            id2item(10229):name(),
            id2item(14223):name(),
        })
        if main_btn == DIALOG_RESULT.QUIT then
            return
        end
        if main_sel == 1 or main_sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            return
        end
        if main_sel == 4 then
            run_cidequest_jangdol(me, npc)
            return
        end
        if main_sel == 5 then
            local code = me:exchange({ ['item'] = { ["금은보화"] = 1 } },
                { ['money'] = 15000 }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_159_CFD39CE5', id2item(14223):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_159_6629806A'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_159_9745423E'), { prev = false, next = false })
            return
        end
        local q = me:quest(quest.QUEST_RABBIT_LIVER)
        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_159_29F0AE8B'), { prev = false, next = false })
            return
        end

        local btn
        local sel = me:list(npc, text('SCRIPT_NPC_159_414E75C5'), { text('SCRIPT_NPC_159_BA0102EF', id2item(20212):name()), text('SCRIPT_NPC_159_CB4B1ECF', id2item(54):name()) },
            { prev = false })
        if sel == nil then
            return
        end

        if sel == 1 then
            ::NPC_159_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_159_3BCB8BB6', id2npc(144):name(), id2item(20212):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_159_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_159_CBDC5131'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_159_0001
            end
            ::NPC_159_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_159_4E648B4F'), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_159_0002
            end
            ::NPC_159_0004::
            local choice, list_btn = me:list(npc, text('SCRIPT_NPC_159_1A111685'), { text('SCRIPT_NPC_159_4B7B075E') }, { prev = false })
            if choice == nil or choice ~= 1 then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_159_6B8AD197'),
                { prev = false, next = false })
            return
        end
        if q:completed() or q:step() ~= 1 then
            me:dialog(npc, text('SCRIPT_NPC_159_C5026302', id2item(54):name()), { prev = false, next = false })
            return
        end
        if not me:has_items(ITEM_NEURAEJINDO, 1) then
            me:dialog(npc, text('SCRIPT_NPC_159_3D53DD30', id2item(54):name()), { prev = false, next = false })
            return
        end
        if not me:rmitem(ITEM_NEURAEJINDO, 1, ITEM_DELETE_TYPE.GIVE) then
            me:dialog(npc, text('SCRIPT_NPC_159_3D53DD30', id2item(54):name()), { prev = false, next = false })
            return
        end
        q:step(2)
        me:push_achievement(ACHIEVEMENT_RABBIT_CATCH, text('SCRIPT_NPC_159_FF236B5F', id2mob(37):name()), 7, 1)
        ::NPC_159_0005::
        btn = me:dialog(npc, text('SCRIPT_NPC_159_7676DDFF'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_159_0006::
        btn = me:dialog(npc, text('SCRIPT_NPC_159_602CD7C6'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_159_0005
        end
        ::NPC_159_0007::
        btn = me:dialog(npc, text('SCRIPT_NPC_159_3F20EFF4'),
            { prev = true, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_159_0006
        end
    end
}
