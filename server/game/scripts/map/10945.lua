-- map: 달맞이다리


return {
    on_bridge_buff = function(me)
        if me == nil or not me:is(OBJECT_TYPE.CHARACTER) then
            return
        end
        me:buff('다리밟기', 600)
        me:message(text('SCRIPT_MAP_10945_64CCC8EA', id2spell(66):name()), MESSAGE_TYPE.STATE)
    end,
}
