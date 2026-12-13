-- map: 약수터
-- Spring tiles (54-60, 13): dest=script warps -> on_jungyang_spring

local festival = require('lib.festival')
local quest = require('lib.quest')

local function on_jungyang_spring(me)
    if me == nil or not me:is(OBJECT_TYPE.CHARACTER) then
        return
    end
    if not festival.is('중양절') then
        return
    end
    local q = quest.get_annual(me, quest.QUEST_JUNGYANG_SPRING)
    if q ~= nil and q:completed() then
        return
    end

    local sel, list_btn = me:list(me, text('SCRIPT_MAP_10952_0FDED2BF'), {
        text('MESSAGE_YES_CASUAL'),
        text('SCRIPT_NPC_352_39AC1373'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end

    if not festival.is('중양절') then
        return
    end
    q = quest.get_annual(me, quest.QUEST_JUNGYANG_SPRING)
    if q ~= nil and q:completed() then
        return
    end

    if me:mkitem('약신의물병', 1) == nil then
        me:dialog(me, text('SCRIPT_MAP_10952_27BC3EB6', id2item(60058):name()), { prev = false, next = false })
        return
    end

    if q == nil then
        q = me:start_quest(quest.QUEST_JUNGYANG_SPRING)
    end
    if q ~= nil then
        q:complete()
        festival.mark_completed_year(q)
    end

    local btn = me:dialog(me, text('SCRIPT_MAP_10952_37321D9B', id2item(60058):name()),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
end

return {
    on_jungyang_spring = on_jungyang_spring,
}
