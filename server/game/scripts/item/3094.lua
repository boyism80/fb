-- item: 갈색시약
local spell = require('lib.spell')

local BUFF = '시약무장'
local MP = 30

return {
    on_activated = function(me, item)
        local name = item:model():name()
        if me:mp() < MP then
            spell.message_mp_lack(me)
            me:mkitem(name, 1)
            return
        end
        if me:isbuff(table.unpack(spell.relative_buff_name(BUFF))) then
            spell.message_already_buffed(me)
            me:mkitem(name, 1)
            return
        end
        me:cast(BUFF)
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
