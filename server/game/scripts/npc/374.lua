-- npc: 소림사둔갑술
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_374_D8AEC8D2', text('MAP_NAME_12187')), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_374_96479203'), {
            text('SCRIPT_NPC_374_AAF2DA4E'),
            text('SCRIPT_NPC_374_F2DBB304'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        local five_elements_formation_name = id2item(5063):name()
        if sel == 1 then
            btn = me:dialog(npc, text('SCRIPT_NPC_374_C7F45A61'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_374_3C20A8AA', text('MAP_NAME_12187')),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_374_7B77F636', five_elements_formation_name),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_374_BF23B34D', five_elements_formation_name),
                { prev = false, next = false })
            return
        end

        if sel == 2 then
            btn = me:dialog(npc, text('SCRIPT_NPC_374_13E1D4E1', five_elements_formation_name),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_374_6817961F'), {
                text('SCRIPT_NPC_374_88E2F994'),
                text('SCRIPT_NPC_374_DE3F2FA0'),
                text('SCRIPT_NPC_374_AEE877E8'),
                text('SCRIPT_NPC_374_93BDAF8E'),
                text('SCRIPT_NPC_374_B2308573'),
            }, { prev = false })
            if list_btn2 == DIALOG_RESULT.QUIT then
                return
            end

            if sel2 == 1 then
                if me:spell("소림경수둔갑술") then
                    me:dialog(npc, text('SCRIPT_NPC_374_82B8E18C'), { prev = false, next = false })
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_EEEC55F9', id2mob(430):name(), id2mob(532):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_374_000FB02F', five_elements_formation_name),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_E67DDA2F', id2item(3101):name(), id2item(2200):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:has_items("구기자", 5) then
                    me:dialog(npc, text('SCRIPT_NPC_374_A323CBD8', id2item(3101):name(), text('MAP_NAME_861')), { prev = false, next = false })
                    return
                end
                if not me:has_items("동동주", 3) then
                    me:dialog(npc, text('SCRIPT_NPC_374_85A54354', id2item(2200):name(), text('MAP_NAME_12191')), { prev = false, next = false })
                    return
                end
                if me:money() < 200 then
                    me:dialog(npc, text('SCRIPT_NPC_374_87E04396', text('MAP_NAME_12187')), { prev = false, next = false })
                    return
                end
                local code = me:exchange({ ['item'] = { ["구기자"] = 5, ["동동주"] = 3 }, ['money'] = 200 },
                    { ['spell'] = { "소림경수둔갑술" } })
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
                    return
                elseif code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_374_639EA56F'), { prev = false, next = false })
                    return
                end
            elseif sel2 == 2 then
                if me:spell("소림천구둔갑술") then
                    me:dialog(npc, text('SCRIPT_NPC_374_82B8E18C'), { prev = false, next = false })
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_B4AEDBBE'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_0A414E8D', id2item(3101):name(), id2item(2204):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:has_items("구기자", 10) then
                    me:dialog(npc, text('SCRIPT_NPC_374_A323CBD8', id2item(3101):name(), text('MAP_NAME_861')), { prev = false, next = false })
                    return
                end
                if not me:has_items("백세주", 5) then
                    me:dialog(npc, text('SCRIPT_NPC_374_85A54354', id2item(2204):name(), text('MAP_NAME_12191')), { prev = false, next = false })
                    return
                end
                if me:money() < 1000 then
                    me:dialog(npc, text('SCRIPT_NPC_374_87E04396', text('MAP_NAME_12187')), { prev = false, next = false })
                    return
                end
                local code = me:exchange({ ['item'] = { ["구기자"] = 10, ["백세주"] = 5 }, ['money'] = 1000 },
                    { ['spell'] = { "소림천구둔갑술" } })
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
                    return
                elseif code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_374_639EA56F'), { prev = false, next = false })
                    return
                end
            elseif sel2 == 3 then
                if me:spell("소림후둔갑술") then
                    me:dialog(npc, text('SCRIPT_NPC_374_82B8E18C'), { prev = false, next = false })
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_8BD81967'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_74E007F3', id2item(3101):name(), id2item(2204):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:has_items("구기자", 20) then
                    me:dialog(npc, text('SCRIPT_NPC_374_A323CBD8', id2item(3101):name(), text('MAP_NAME_861')), { prev = false, next = false })
                    return
                end
                if not me:has_items("백세주", 10) then
                    me:dialog(npc, text('SCRIPT_NPC_374_85A54354', id2item(2204):name(), text('MAP_NAME_12191')), { prev = false, next = false })
                    return
                end
                if me:money() < 5000 then
                    me:dialog(npc, text('SCRIPT_NPC_374_87E04396', text('MAP_NAME_12187')), { prev = false, next = false })
                    return
                end
                local code = me:exchange({ ['item'] = { ["구기자"] = 20, ["백세주"] = 10 }, ['money'] = 5000 },
                    { ['spell'] = { "소림후둔갑술" } })
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
                    return
                elseif code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_374_639EA56F'), { prev = false, next = false })
                    return
                end
            elseif sel2 == 4 then
                btn = me:dialog(npc, text('SCRIPT_NPC_374_D603F9C2'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_374_F4FEF63E', five_elements_formation_name, five_elements_formation_name, five_elements_formation_name),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_374_BB1F5215', five_elements_formation_name),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_A07921EC', five_elements_formation_name, five_elements_formation_name),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local code = me:exchange({ ['money'] = 50000 },
                    { ['item'] = { ["소림오행진"] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_374_87E04396', text('MAP_NAME_12187')), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_374_27BC3EB6', five_elements_formation_name), { prev = false, next = false })
                    return
                end
            elseif sel2 == 5 then
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_374_70CA827E'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_374_5E7DC144', five_elements_formation_name),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_374_63558A7F', id2item(5064):name()),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_624B583F', id2item(5064):name()),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local code = me:exchange({ ['money'] = 500000 },
                    { ['item'] = { ["진소림오행진"] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_374_87E04396', text('MAP_NAME_12187')), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_374_27BC3EB6', id2item(5064):name()), { prev = false, next = false })
                    return
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
                return
            end

            btn = me:dialog(npc, text('SCRIPT_NPC_336_B0476648'),
                { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        end
    end
}
