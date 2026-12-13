-- npc: 백몽연
local quest = require('lib.quest')
local enum = require('lib.enum')

local function run_material_list(me, npc, q)
    ::NPC_353_0008::
    local btn = me:dialog(npc,
        text('SCRIPT_NPC_353_1BF977E2', text('MAP_NAME_10953'), text('MAP_NAME_10953'), text('MAP_NAME_10941')),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_353_0009::
    btn = me:dialog(npc, text('SCRIPT_NPC_353_E7B70623', text('MAP_NAME_10942'), text('MAP_NAME_10942')), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_353_0008
    end
    ::NPC_353_0010::
    btn = me:dialog(npc, text('SCRIPT_NPC_353_21976573', text('MAP_NAME_10935'), text('MAP_NAME_10938')),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_353_0009
    end
    ::NPC_353_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_353_22E47259', text('MAP_NAME_10937'), text('MAP_NAME_10933')),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_353_0010
    end

    ::NPC_353_0012::
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_353_1F62EBA8'), { text('SCRIPT_NPC_353_0F2223F7'), text('SCRIPT_NPC_353_84EDC432') }, { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_353_0011
    end
    if sel == 1 then
        run_material_list(me, npc, q)
        return
    end
    if sel ~= 2 then
        return
    end

    if q == nil then
        q = me:start_quest(quest.QUEST_BAEK_MONGYEON)
        if q == nil then
            return
        end
    end
    q:step(1)
    require('lib.festival').stamp_lunar_year(q)
    me:dialog(npc, text('SCRIPT_NPC_353_63AB8BC9', text('MAP_NAME_10942')),
        { prev = false, next = false })
end

local function run_hand_in(me, npc)
    local q = quest.get_annual(me, quest.QUEST_BAEK_MONGYEON)
    if q == nil or q:completed() then
        return
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_353_EC6F4237'), {
        text('SCRIPT_NPC_353_62008B96'),
        text('SCRIPT_NPC_353_DE5FF7C6', id2item(12426):name()),
        text('SCRIPT_NPC_353_445D5B8F'),
        text('SCRIPT_NPC_353_992192BF', id2item(12428):name())
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == nil then
        return
    end

    if sel == 1 then
        if not me:has_items("연", 1) then
            me:dialog(npc, text('SCRIPT_NPC_353_A6955496', text('MAP_NAME_10953')), { prev = false, next = false })
            return
        end
        if not me:has_items("실패", 1) then
            me:dialog(npc, text('SCRIPT_NPC_353_5BA1BA64', text('MAP_NAME_10941')), { prev = false, next = false })
            return
        end
        if not me:rmitem({ ["연"] = 1, ["실패"] = 1 }, ITEM_DELETE_TYPE.GIVE) then
            return
        end
        -- Items already taken: dialogs must not abort the holiday screen.
        if me:dialog(npc, text('SCRIPT_NPC_353_6212EB7E'), { prev = false, next = true }) ~= DIALOG_RESULT.QUIT then
            me:dialog(npc, text('SCRIPT_NPC_353_2FB311AD'), { prev = false, next = false })
        end
        me:holyday_screen(1, 2, { 6, 8 })
        return
    end

    if sel == 2 then
        if not me:has_items("제기", 1) then
            me:dialog(npc, text('SCRIPT_NPC_353_CCEB7AB2', text('MAP_NAME_10942')), { prev = false, next = false })
            return
        end
        if not me:has_items("깨진김장독", 1) then
            me:dialog(npc, text('SCRIPT_NPC_353_0BB745E0', id2item(12426):name(), text('MAP_NAME_10935')), { prev = false, next = false })
            return
        end
        if not me:rmitem({ ["제기"] = 1, ["깨진김장독"] = 1 }, ITEM_DELETE_TYPE.GIVE) then
            return
        end
        -- Items already taken: dialogs must not abort the holiday screen.
        if me:dialog(npc, text('SCRIPT_NPC_353_76F5E12A'), { prev = false, next = true }) ~= DIALOG_RESULT.QUIT then
            me:dialog(npc, text('SCRIPT_NPC_353_B1A8F464'), { prev = false, next = false })
        end
        me:holyday_screen(0, 2, { 9, 7 })
        return
    end

    if sel == 3 then
        if not me:has_items("널", 1) then
            me:dialog(npc, text('SCRIPT_NPC_353_2BE71ABB', text('MAP_NAME_10937')), { prev = false, next = false })
            return
        end
        if not me:has_items("찌그러진냄비", 1) then
            me:dialog(npc, text('SCRIPT_NPC_353_32845909', id2item(12427):name(), text('MAP_NAME_10938')), { prev = false, next = false })
            return
        end
        if not me:rmitem({ ["널"] = 1, ["찌그러진냄비"] = 1 }, ITEM_DELETE_TYPE.GIVE) then
            return
        end
        -- Items already taken: dialog must not abort the holiday screen.
        me:dialog(npc, text('SCRIPT_NPC_353_27ABB45C'), { prev = false, next = false })
        me:holyday_screen(2, 3, { 12, 5 })
        return
    end

    if sel == 4 then
        local code = me:exchange({ ['item'] = { ["벌레쫓는부적"] = 2 } },
            { ['item'] = { ["중화절부적"] = 1, ["세시마을비서"] = 10 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_353_30CDF643', id2item(12428):name(), text('MAP_NAME_10933')), { prev = false, next = false })
            return
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_353_77C9B29B'), { prev = false, next = false })
            return
        end
        q:complete()
        require('lib.festival').mark_completed_year(q)
        local btn = me:dialog(npc, text('SCRIPT_NPC_353_FAEF02F6'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_353_2CA6A4A0'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_353_3528E065', id2item(12429):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_353_A595971C', id2item(60027):name(), text('MAP_NAME_10932')), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_353_3FA2058A'), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        ::NPC_353_0001::
        local btn = me:dialog(npc, text('SCRIPT_NPC_353_85FACB52', id2npc(353):name()), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if not require('lib.festival').is('중화절') then
            return
        end

        local q = quest.get_annual(me, quest.QUEST_BAEK_MONGYEON)

        ::NPC_353_0002::
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_134_2BD829F4'), {
            text('SCRIPT_NPC_353_86C8738D'),
            text('SCRIPT_NPC_353_DD0B0347'),
            text('SCRIPT_NPC_353_DE23E789')
        }, { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_353_0001
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            ::NPC_353_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_353_FF4AA1BD'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_353_0004::
            btn = me:dialog(npc, text('SCRIPT_NPC_353_867E5708'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_353_0003
            end
            ::NPC_353_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_353_C15793C0'),
                { prev = true, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_353_0004
            end
            return
        end

        if sel == 2 then
            ::NPC_353_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_353_FCF4F0F3'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            if q == nil or (q:completed() == false and q:step() < 1) then
                ::NPC_353_0007::
                local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_353_2CDEE4BC', text('MAP_NAME_10932')), { text('SCRIPT_NPC_353_FC0E064A'), text('SCRIPT_NPC_353_3188336F') },
                    { prev = true })
                if list_btn2 == DIALOG_RESULT.QUIT then
                    return
                end
                if list_btn2 == DIALOG_RESULT.PREV then
                    goto NPC_353_0006
                end
                if sel2 == nil or sel2 ~= 1 then
                    if sel2 == 2 then
                        me:dialog(npc, text('SCRIPT_NPC_353_19A2B122'), { prev = false, next = false })
                    end
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_353_7FC3D8C6'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                run_material_list(me, npc, q)
            else
                local btn = me:dialog(npc,
                    text('SCRIPT_NPC_353_1BF977E2', text('MAP_NAME_10953'), text('MAP_NAME_10953'), text('MAP_NAME_10941')),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_353_E7B70623', text('MAP_NAME_10942'), text('MAP_NAME_10942')), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_353_21976573', text('MAP_NAME_10935'), text('MAP_NAME_10938')),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_353_22E47259', text('MAP_NAME_10937'), text('MAP_NAME_10933')),
                    { prev = false, next = false })
            end
            return
        end

        if sel == 3 then
            if q and q:completed() then
                me:dialog(npc, text('SCRIPT_NPC_353_3FA2058A'), { prev = false, next = false })
                return
            end
            run_hand_in(me, npc)
            return
        end
    end
}
