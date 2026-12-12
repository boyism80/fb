-- npc: 암흑귀인
local quest = require('lib.quest')
local PARENT_MAP_GWIMUN_ID = 25346

return {
    on_click = function(me, npc)
        local cur = me:map()
        if cur then
            local root = cur:model():root()
            if root == nil or root:id() ~= PARENT_MAP_GWIMUN_ID then
                me:dialog(npc, text('SCRIPT_NPC_551_206B955D'), { prev = false, next = false })
                return
            end
        end
        local q = me:quest(quest.QUEST_GMD_SAVED)
        local saved_map = (q and q:param() and q:param() ~= "") and q:param() or "귀문암동대기실"
        local sel, btn = me:list(npc, text('SCRIPT_NPC_551_A41BA723', saved_map), {
            text('SCRIPT_NPC_551_56F6C5C8'),
            text('SCRIPT_NPC_551_6AF3477F'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            if not me:has_items("귀문흑색부적", 1) then
                me:dialog(npc, text('SCRIPT_NPC_551_3FB1410C'), { prev = false, next = false })
                return
            end
            local map = name2map(saved_map)
            if map == nil then
                me:dialog(npc, text('SCRIPT_NPC_338_1562EA1A'), { prev = false, next = false })
                return
            end
            local x = math.random(10, 15)
            local y = math.random(12, 20)
            me:map(map, x, y, {
                before = {
                    script = 'scripts/npc/551.lua',
                    func = 'on_before_warp',
                },
            })
        else
            me:dialog(npc, text('SCRIPT_NPC_551_9527F947'), { prev = false, next = false })
        end
    end,

    on_before_warp = function(me)
        if not me:rmitem("귀문흑색부적", 1, ITEM_DELETE_TYPE.GIVE) then
            return false
        end
        local q = me:start_quest(quest.QUEST_GMD_SAVED)
        if q then
            q:param("귀문암동대기실")
        end
        return true
    end,
}
