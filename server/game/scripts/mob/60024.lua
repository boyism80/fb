-- mob: 술취한호랑이

local festival = require('lib.festival')

local WINE = '국화주'
local RESET_X = 52
local RESET_Y = 247
local CHAT = text('SCRIPT_MOB_60024_9914C1E4', id2item(60057):name())
local CHAT_CHANCE = 1 / 30

local function handle_hit(me, you)
    if you == nil or not you:is(OBJECT_TYPE.CHARACTER) then
        return
    end
    if me:hp() == 0 then
        return
    end
    if not festival.is('중양절') then
        return
    end

    if you:has_items(WINE, 1) then
        you:rmitem(WINE, 1, ITEM_DELETE_TYPE.REMOVED)
        you:dialog(me, text('SCRIPT_MOB_60024_929356CD'), { prev = false, next = false, immediate = true })
    else
        local map = me:map()
        if map ~= nil then
            you:map(map, RESET_X, RESET_Y)
        end
    end
end

return {
    on_init = function(model)
        model:idle(CHAT_CHANCE, 'on_chat')
        model:damaged('on_mob_damaged')
    end,

    on_chat = function(me)
        me:chat(CHAT)
    end,

    on_mob_damaged = function(me, you)
        handle_hit(me, you)
    end,

    on_mob_spell_hit = function(me, you, spell)
        handle_hit(me, you)
        return false
    end,
}
