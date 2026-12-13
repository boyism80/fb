-- npc: 방송

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_73_468679DF'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_73_0001::
        if not me:has_items("방송쿠폰", 1) then
            local btn = me:dialog(npc, text('SCRIPT_NPC_73_24FDCA28', id2item(20235):name()), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return;
        end

        local message = me:input(npc, text('SCRIPT_NPC_73_80C3CD48'), { top = text('SCRIPT_NPC_73_245D22BB'), bottom = text('SCRIPT_NPC_73_CB361226'), maxlen = 35, prev = true })
        if message == DIALOG_RESULT.QUIT then
            return;
        end

        if message == DIALOG_RESULT.PREV then
            goto NPC_73_0001
        end

        if type(message) ~= 'string' or message == '' or #CP949(message) > 35 then
            me:dialog(npc, text('SCRIPT_NPC_73_F50876B0'), { prev = false, next = false })
            return
        end

        if not me:rmitem("방송쿠폰", 1, ITEM_DELETE_TYPE.GIVE) then
            return
        end
        me:shout(message, "###[{}]>>{}", MESSAGE_TYPE.WORLD, BROADCAST_TYPE.GLOBAL, { log = 'broadcast_coupon' })
    end
}
