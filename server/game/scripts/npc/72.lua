-- npc: 폭12지입장

return {
    on_click = function(me, npc)
        local selected, button = me:pursuit(npc, text('SCRIPT_NPC_72_4F604C01'), { text('SCRIPT_NPC_72_13F97C3F'), text('SCRIPT_NPC_72_3B6A3DAB') })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if selected == 1 then
            ::NPC_72_0001::
            button = me:dialog(npc, text('SCRIPT_NPC_72_CA4AC0D7'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_72_0002::
            button = me:dialog(npc, text('SCRIPT_NPC_72_4F1F526B'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0001
            end

            ::NPC_72_0003::
            button = me:dialog(npc, text('SCRIPT_NPC_72_2710857F'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0002
            end

            ::NPC_72_0004::
            button = me:dialog(npc, text('SCRIPT_NPC_72_26F5BB7B'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0003
            end

            selected, button = me:list(npc, text('SCRIPT_NPC_72_723C4F73'), { text('SCRIPT_NPC_72_3F942A36'), text('SCRIPT_NPC_72_7F8D4191') },
                { prev = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0004
            end

            if selected == 2 then
                me:dialog(npc, text('SCRIPT_NPC_72_539A6B5F'), { prev = false, next = false })
                return
            end

            ::NPC_72_0005::
            button = me:dialog(npc, text('SCRIPT_NPC_72_6E53FA25'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_72_0006::
            button = me:dialog(npc, text('SCRIPT_NPC_72_72173003'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0005
            end

            ::NPC_72_0007::
            button = me:dialog(npc, text('SCRIPT_NPC_72_0519653F'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0006
            end

            selected, button = me:list(npc, text('SCRIPT_NPC_72_505A7C03'), { text('SCRIPT_NPC_72_28E6BE26'), text('SCRIPT_NPC_72_7F8D4191') }, { prev = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0007
            end

            if selected == 2 then
                return
            end

            button = me:dialog(npc, text('SCRIPT_NPC_72_F6AD33C2'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            local map = id2map(1948)
            if map == nil then
                me:dialog(npc, text('MESSAGE_ASSET_INVALID_MAP_NAME'), { prev = false, next = false })
                return
            end
            local x = 25 + math.random(1, 10)
            local y = 12 + math.random(1, 5)
            me:map(map, { x, y })

        elseif selected == 2 then
            ::NPC_72_0010::
            button = me:dialog(npc, text('SCRIPT_NPC_72_562224A2'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_72_0011::
            button = me:dialog(npc, text('SCRIPT_NPC_72_B30066BC'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0010
            end

            ::NPC_72_0012::
            button = me:dialog(npc, text('SCRIPT_NPC_72_9F88659F'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0011
            end

            ::NPC_72_0013::
            button = me:dialog(npc, text('SCRIPT_NPC_72_0E481179'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0012
            end

            selected, button = me:list(npc, text('SCRIPT_NPC_72_EF63DA36'), { text('SCRIPT_NPC_72_A65EBAC9'), text('SCRIPT_NPC_72_B3F621F9') }, { prev = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_72_0013
            end

            if selected == 2 then
                me:dialog(npc, text('SCRIPT_NPC_72_539A6B5F'), { prev = false, next = false })
                return
            end

            button = me:dialog(npc, text('SCRIPT_NPC_72_8194E6D9'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            local map_ids = { 33010, 33011, 33012, 33013, 33014 }
            local map = id2map(map_ids[math.random(1, #map_ids)])
            if map == nil then
                me:dialog(npc, text('MESSAGE_ASSET_INVALID_MAP_NAME'), { prev = false, next = false })
                return
            end
            me:map(map)
        end
    end
}
