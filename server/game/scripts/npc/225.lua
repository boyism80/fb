-- npc: 현무성문지기
local castle_lib = require('lib.castle')

local TOTEM = '현무'
local DIVINE_BEAST_ID = DIVINE_BEAST.BLACK_TORTOISE

return {
    on_click = function(me, npc)
        local selected, button = me:pursuit(npc, text('SCRIPT_NPC_225_4F604C01'), { text('SCRIPT_NPC_225_E0882914', name2mob(TOTEM):name()) })
        if button == DIALOG_RESULT.QUIT or selected ~= 1 then
            return
        end

        castle_lib.enter_castle(me, npc, TOTEM, DIVINE_BEAST_ID)
    end,

    on_join = function(me, npc)
        return castle_lib.enter_castle(me, npc, TOTEM, DIVINE_BEAST_ID)
    end
}
