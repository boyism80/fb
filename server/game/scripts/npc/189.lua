-- npc: 영채
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local selected, button = me:pursuit(npc, text('SCRIPT_NPC_189_4F604C01'), { id2item(20235):name(), text('SCRIPT_NPC_189_7BF37F7F', id2item(638):name()) })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if selected == 1 then
            button = me:dialog(npc, text('SCRIPT_NPC_189_30C81910', id2item(20235):name()), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            selected, button = me:list(npc, text('SCRIPT_NPC_189_61A13B27', id2item(20235):name(), id2item(20235):name()),
                { text('SCRIPT_NPC_189_0377E9E8'), text('SCRIPT_NPC_189_6B2B8F99') })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            if selected == 1 then
                if me:level() < 21 then
                    me:dialog(npc, text('SCRIPT_NPC_189_AAC49FA3'), { prev = false, next = false })
                    return
                end

                local code = me:exchange({ money = 100 }, { item = { ['방송쿠폰'] = 1 } })
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_189_E91EB7E6', id2item(20235):name()), { prev = false, next = false })
                    return
                elseif code ~= enum.exchange_result.OK then
                    me:dialog(npc, text('SCRIPT_NPC_117_5A605341'), { prev = false, next = false })
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_189_1ABA4A8C'), { prev = false, next = false })
            end
            return
        end

        if selected == 2 then
            button = me:dialog(npc, text('SCRIPT_NPC_189_F20974A0', id2item(638):name(), id2item(639):name(), id2item(10258):name()),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            selected, button = me:list(npc, text('SCRIPT_NPC_189_7F7B93AD', id2item(638):name()), { text('MESSAGE_YES'), text('SCRIPT_NPC_189_8152FF36') })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            if selected ~= 1 then
                return
            end

            local items = me:items()
            local count_by_name = {}
            if items ~= nil then
                for _, item in pairs(items) do
                    local name = item:model():name()
                    count_by_name[name] = (count_by_name[name] or 0) + item:count()
                end
            end

            if (count_by_name['말린지네'] or 0) < 7 then
                me:dialog(npc, text('SCRIPT_NPC_189_880EACA9'), { prev = false, next = false })
                return
            end

            local dress_names = { '웨딩드레스1', '웨딩드레스2', '웨딩드레스3', '웨딩드레스4', '웨딩드레스5', '웨딩드레스6', '웨딩드레스7' }
            for _, name in ipairs(dress_names) do
                if (count_by_name[name] or 0) < 1 then
                    me:dialog(npc, text('SCRIPT_NPC_189_880EACA9'), { prev = false, next = false })
                    return
                end
            end

            local cost = { ['말린지네'] = 7 }
            for _, name in ipairs(dress_names) do
                cost[name] = 1
            end
            local rand = math.random(1, 4)
            local result_name = '웨딩드레스' .. (rand + 7)
            local code = me:exchange({ ['item'] = cost },
                { ['item'] = { [result_name] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_189_880EACA9'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_117_5A605341'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_189_6DB55291'), { prev = false, next = false })
        end
    end
}
