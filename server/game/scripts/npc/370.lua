-- npc: 도나영
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOJAECHUN)
        local dojaechun_one = (q and (q:step() == 1 or q:completed()))

        if not dojaechun_one then
            ::NPC_370_0000::
            local button = me:dialog(npc, text('SCRIPT_NPC_370_CCA5E974'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            button = me:dialog(npc, text('SCRIPT_NPC_370_DCD033F2', text('MAP_NAME_976')),
                { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_370_0000
            end
            return
        end

        ::NPC_370_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_370_1E160B17', me:name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_370_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_370_42345D26', text('MAP_NAME_976')),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_370_0001
        end

        ::NPC_370_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_370_B5577563', id2item(20139):name(), id2item(10250):name(), id2item(20107):name()), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_370_0002
        end

        local required = {
            ["수정해골"] = 1,
            ["도삭산황금봉"] = 1,
            ["도삭산의서"] = 1,
        }
        if not me:has_items("수정해골", 1) or not me:has_items("도삭산황금봉", 1) or not me:has_items("도삭산의서", 1) then
            return
        end

        ::NPC_370_0004::
        button = me:dialog(npc, text('SCRIPT_NPC_370_6BB5EDDF'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_370_0005::
        button = me:dialog(npc, text('SCRIPT_NPC_370_9A553C9F'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_370_0004
        end

        local sel, btn = me:list(npc, text('SCRIPT_NPC_370_F35A497B'), { text('SCRIPT_NPC_370_265CB6FC'), text('SCRIPT_NPC_370_6BB3A793') }, { prev = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_370_0005
        end
        if sel == nil or sel ~= 1 then
            return
        end

        local map = id2map(14502)
        if map == nil then
            return
        end

        if not me:rmitem(required, ITEM_DELETE_TYPE.GIVE) then
            return
        end

        local entered = me:map(map, { 30, 46 }, {
            before = {
                script = 'scripts/npc/370.lua',
                func = 'on_before_warp',
            },
        })
        if entered ~= true then
            for name, count in pairs(required) do
                me:mkitem(name, count)
            end
        end
    end,

    on_before_warp = function(me)
        broadcast(text('SCRIPT_NPC_370_5A211CCF', me:name(), text('MAP_NAME_976')), MESSAGE_TYPE.WORLD,
            BROADCAST_TYPE.WORLD)
        me:push_achievement(44, text('SCRIPT_NPC_370_5B5FA93D', text('MAP_NAME_976')), 6, 25)
        return true
    end,
}
