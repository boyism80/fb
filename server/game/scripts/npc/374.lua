-- npc: 소림사둔갑술
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_374_AA88FC16'), { prev = false, next = true })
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

        if sel == 1 then
            btn = me:dialog(npc, text('SCRIPT_NPC_374_C7F45A61'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_374_8B2AA47B'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_374_5632C8CE'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_374_01FBB4CA'),
                { prev = false, next = false })
            return
        end

        if sel == 2 then
            btn = me:dialog(npc, text('SCRIPT_NPC_374_CE1BFB81'),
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
                btn = me:dialog(npc, text('SCRIPT_NPC_374_7EAE3109'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_374_75CE0ADD'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_B528667A'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:has_items("구기자", 5) then
                    me:dialog(npc, text('SCRIPT_NPC_374_3011E6A1'), { prev = false, next = false })
                    return
                end
                if not me:has_items("동동주", 3) then
                    me:dialog(npc, text('SCRIPT_NPC_374_3DECBF68'), { prev = false, next = false })
                    return
                end
                if me:money() < 200 then
                    me:dialog(npc, text('SCRIPT_NPC_374_19329CCA'), { prev = false, next = false })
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
                btn = me:dialog(npc, text('SCRIPT_NPC_374_B66DB4C8'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:has_items("구기자", 10) then
                    me:dialog(npc, text('SCRIPT_NPC_374_3011E6A1'), { prev = false, next = false })
                    return
                end
                if not me:has_items("백세주", 5) then
                    me:dialog(npc, text('SCRIPT_NPC_374_A3062A5E'), { prev = false, next = false })
                    return
                end
                if me:money() < 1000 then
                    me:dialog(npc, text('SCRIPT_NPC_374_19329CCA'), { prev = false, next = false })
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
                btn = me:dialog(npc, text('SCRIPT_NPC_374_B0E4BF32'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:has_items("구기자", 20) then
                    me:dialog(npc, text('SCRIPT_NPC_374_3011E6A1'), { prev = false, next = false })
                    return
                end
                if not me:has_items("백세주", 10) then
                    me:dialog(npc, text('SCRIPT_NPC_374_A3062A5E'), { prev = false, next = false })
                    return
                end
                if me:money() < 5000 then
                    me:dialog(npc, text('SCRIPT_NPC_374_19329CCA'), { prev = false, next = false })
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
                    text('SCRIPT_NPC_374_25A9EEB9'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_374_4F849AB7'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_067855E2'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local code = me:exchange({ ['money'] = 50000 },
                    { ['item'] = { ["소림오행진"] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_374_19329CCA'), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_374_A5A748F1'), { prev = false, next = false })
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
                    text('SCRIPT_NPC_374_75D16BBF'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_374_665ED72F'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_374_1200F70E'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local code = me:exchange({ ['money'] = 500000 },
                    { ['item'] = { ["진소림오행진"] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_374_19329CCA'), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_374_94C35551'), { prev = false, next = false })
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
