-- npc: 도삭산대신선
local quest = require('lib.quest')
local enum = require('lib.enum')
local spell = require('lib.spell')

local BLESSING_SEC = 180

local BLESSINGS = { '보호', '무장' }

local DOSAK_ROOTS = {
    [976]   = true,
    [1059]  = true,
    [1079]  = true,
    [1099]  = true,
    [1119]  = true,
    [1139]  = true,
    [1159]  = true,
    [1179]  = true,
    [1279]  = true,
    [1379]  = true,
    [14503] = true,
}

local function bless_dosak()
    for _, map in pairs(maps()) do
        local model = map:model()
        local root = model and model:root()
        if root and DOSAK_ROOTS[root:id()] and #map:objects(OBJECT_TYPE.CHARACTER) > 0 then
            for _, life in pairs(map:objects(OBJECT_TYPE.LIFE)) do
                for _, name in ipairs(BLESSINGS) do
                    if not life:isbuff(table.unpack(spell.relative_buff_name(name))) then
                        life:buff(name, BLESSING_SEC)
                    end
                end
            end
        end
    end
end

local function leave(me)
    local map = id2map(1034)
    if map then
        me:map(map, { 14, 14 })
    end
end

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOJAECHUN)
        if q == nil or q:completed() or q:step() ~= 1 or not me:has_items("신선의책", 1) then
            leave(me)
            return
        end

        ::NPC_368_0000::
        local button = me:dialog(npc, text('SCRIPT_NPC_368_1D8A4032', id2item(20134):name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_368_0001::
        button = me:dialog(npc, text('SCRIPT_NPC_368_9D287C35', id2item(20134):name(), text('MAP_NAME_976')),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_368_0000
        end

        ::NPC_368_0002::
        button = me:dialog(npc,
            text('SCRIPT_NPC_368_ABC94A5B', id2item(20134):name(), text('MAP_NAME_976'), id2item(20107):name(), text('MAP_NAME_976')),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_368_0001
        end

        button = me:dialog(npc, text('SCRIPT_NPC_368_DBB4327A'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local code = me:exchange({ ['item'] = { ["신선의책"] = 1 } },
            { ['item'] = { ["도삭산의서"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_368_A5637DEF', id2item(20134):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_368_8D36395C'), { prev = false, next = false })
            return
        end

        me:push_achievement(47, text('SCRIPT_NPC_368_1AAF2B6C', text('MAP_NAME_976')), 6, 25)
        q:complete()
        broadcast(text('SCRIPT_NPC_368_1042084E', me:name(), id2item(20107):name()), MESSAGE_TYPE.WORLD,
            BROADCAST_TYPE.WORLD)
        bless_dosak()

        leave(me)
    end
}
