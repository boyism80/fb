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
    if pn == 1 and me:has_items(ITEM_NEURAEJINDO, 1) then
        local btn = me:dialog(npc, text('SCRIPT_NPC_159_7218D2DE'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if not me:rmitem(ITEM_NEURAEJINDO, 1, ITEM_DELETE_TYPE.GIVE) then
            return
        end
        q:progress(2)
        me:dialog(npc, text('SCRIPT_NPC_159_01EE9383'), { prev = false, next = false })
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
    local list_4, b4 = me:list(npc, text('SCRIPT_NPC_159_A2194762'), { text('SCRIPT_NPC_159_EF989D90'), text('SCRIPT_NPC_159_E5470FEA') }, { prev = false })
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
        local main_sel, main_btn = me:pursuit(npc, "안녕하세요. 어떻게 오셨나요?", {
            npc_lib.label_buy(),
            npc_lib.label_sell(),
            text('SCRIPT_NPC_144_83842B9D'),
            text('SCRIPT_NPC_159_BB33A9CD'),
            text('SCRIPT_NPC_159_4D34CB6C'),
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
                me:dialog(npc, text('SCRIPT_NPC_159_6E24A3A2'), { prev = false, next = false })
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
        local sel = me:list(npc, text('SCRIPT_NPC_159_414E75C5'), { text('SCRIPT_NPC_159_C24513F6'), text('SCRIPT_NPC_159_0A1B40A5') }, { prev = false })
        if sel == nil then
            return
        end

        if sel == 1 then
            ::NPC_159_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_159_5AF4A076'),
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
            me:dialog(npc, text('SCRIPT_NPC_159_7938B7E1'), { prev = false, next = false })
            return
        end
        if not me:has_items(ITEM_NEURAEJINDO, 1) then
            me:dialog(npc, text('SCRIPT_NPC_159_80D14360'), { prev = false, next = false })
            return
        end
        if not me:rmitem(ITEM_NEURAEJINDO, 1, ITEM_DELETE_TYPE.GIVE) then
            me:dialog(npc, text('SCRIPT_NPC_159_80D14360'), { prev = false, next = false })
            return
        end
        q:step(2)
        me:push_achievement(ACHIEVEMENT_RABBIT_CATCH, text('SCRIPT_NPC_159_66E7894D'), 7, 1)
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
