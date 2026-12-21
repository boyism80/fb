local bench    = require("test.bench")
local body     = require("crew.body")
local combat   = require("crew.data.combat")
local errand   = require("crew.errand")
local ground   = require("crew.ground")
local growth   = require("crew.data.growth")
local lesson   = require("crew.lesson")
local tutorial = require("crew.data.tutorial")

local everywhere = setmetatable({}, {
    __index = function()
        return true
    end
})

local function worth(class, level)
    local art = tutorial.arts[1]
    local function rate(spell, at, known, money)
        local stats  = growth[class][at]
        local spells = {}
        for _, entry in ipairs(lesson.lessons(class, 0)) do
            if known == nil and entry.level <= at and entry.money == 0 then
                spells[#spells + 1] = { name = entry.name, slot = 0 }
            end
        end
        for _, name in ipairs(known or {}) do
            spells[#spells + 1] = { name = name, slot = 0 }
        end
        if spell ~= nil then
            spells[#spells + 1] = { name = spell, slot = 0 }
        end
        local member = {
            self = { name = class, class = class, level = at, max_hp = stats.hp, max_mp = stats.mp, int = stats.int, str = stats.str, dex = stats.dex },
            spells = spells
        }
        member.self.sip = errand.sip(stats.mp, money, function()
            return 0
        end, 0)
        local made = body.of(member, body.wards({ member }), { small = { min = 5, max = 10 } }, true)
        local best = ground.choose(ground.crew({ made }), everywhere, {})
        return best ~= nil and { rate = best.rate, money = best.money, lap = best.lap } or nil
    end
    return lesson.spared(class, 0, level, 0, art.spell, art.price, rate)
end

local function named(list, level)
    for _, entry in ipairs(list) do
        if entry.level == level then
            return entry.name
        end
    end
    return nil
end

return {
    { "the white tiger palm saves hunting time for every class but the mage, whose own spells soon outdo it", function()
        bench.equal(worth("MAGE", 5) < combat.walk / 1000, true, "the mage saves less than one step of the trip")
        local poet = worth("POET", 5)
        for _, class in ipairs({ "POET", "ROGUE", "WARRIOR" }) do
            bench.equal(worth(class, 5) > 0, true, class .. " saves time")
        end
        bench.equal(worth("ROGUE", 5) > poet and worth("WARRIOR", 5) > poet, true, "the swingers gain more than the healer")
    end },
    { "a lesson with one spell per divine beast is the one of my beast", function()
        bench.equal(named(lesson.lessons("MAGE", 0), 6), "화염주", "vermilion bird")
        bench.equal(named(lesson.lessons("MAGE", 1), 6), "백열주", "white tiger")
        bench.equal(named(lesson.lessons("MAGE", 3), 6), "뢰진주", "azure dragon")
        bench.equal(named(lesson.lessons("MAGE", 3), 10), "무장", "a plain lesson is the same for every beast")
    end },
    { "only the lesson of my beast is open, and none once it is learned", function()
        local open = lesson.open({ class = "MAGE", beast = 3, level = 6, spells = { { name = "성황령" }, { name = "비영사천문" }, { name = "누리의기원" } } })
        local names = {}
        for _, entry in ipairs(open) do
            names[#names + 1] = entry.name
        end
        bench.equal(table.concat(names, ","), "금강퇴,뢰진주", "open")
        open = lesson.open({
            class = "MAGE",
            beast = 3,
            level = 6,
            spells = { { name = "성황령" }, { name = "비영사천문" }, { name = "누리의기원" }, { name = "뢰진주" }, { name = "금강퇴" } }
        })
        bench.equal(#open, 0, "learned")
    end },
    { "materials held are shared out between the open lessons, and what the trip sells pays for the rest", function()
        local mind = {}
        function mind:recall(_, key)
            return key == "grows" and true or nil
        end
        local bot = {}
        function bot:item_count(name)
            return name == "도토리" and 50 or 0
        end
        local known = {}
        for _, name in ipairs({ "성황령", "비영사천문", "금강퇴", "누리의기원", "백열주", "대지의기원", "무장", "귀환", "백령주", "백열장" }) do
            known[#known + 1] = { name = name }
        end
        local seen  = { class = "MAGE", beast = 1, level = 16, money = 1000, spells = known, capacity = 52, bag = 52 }
        local wants = lesson.wants(mind, bot, seen)
        bench.equal(#wants, 1, "one lesson is short")
        bench.equal(wants[1].name, "도토리", "acorns")
        bench.equal(wants[1].count, 50, "the fifty the other lesson took")
        bench.equal(select(2, lesson.wants(mind, bot, seen)), 70, "the teacher's fee of 바다의기원 is counted with its materials")
        seen.money = 0
        bench.equal(#lesson.wants(mind, bot, seen), 0, "no money, nothing bought")
        bench.equal(#lesson.wants(mind, bot, seen, 570), 1, "the sale of this trip pays")
    end },
    { "one order per material, never more than a slot holds", function()
        local mind = {}
        function mind:recall(_, key)
            return key == "grows" and true or nil
        end
        local bot = {}
        function bot:item_count()
            return 0
        end
        local known = {}
        for _, name in ipairs({ "성황령", "비영사천문", "금강퇴", "누리의기원", "대지의기원", "누리의빛", "백열장", "선풍각" }) do
            known[#known + 1] = { name = name }
        end
        local seen                 = { class = "ROGUE", beast = 0, level = 20, money = 100000, spells = known, capacity = 52, bag = 10 }
        local wants                = lesson.wants(mind, bot, seen)
        local acorns, orders, slot = 0, 0, 0
        for _, want in ipairs(wants) do
            if want.name == "도토리" then
                acorns, orders, slot = acorns + want.count, orders + 1, want.capacity
            end
        end
        bench.equal(orders, 1, "one order")
        bench.equal(acorns <= slot, true, "within a slot")
        bench.equal(acorns > 0, true, "some bought")
        seen.bag = seen.capacity
        bench.equal(#lesson.wants(mind, bot, seen), 0, "a full bag buys no new material")
    end },
    { "a commoner that can take its calling leaves the floor for it once", function()
        local memo, held = {}, 10
        local mind = {}
        function mind:recall(_, key)
            return key == "grows" and true or key == "lesson" and memo or nil
        end
        function mind:remember(_, _, value)
            memo = value
        end
        local bot = {}
        function bot:item_count()
            return held
        end
        bench.equal(lesson.ready(mind, bot, { class = "NONE", level = 5 }), "enroll:5", "level and offering met")
        bench.equal(lesson.ready(mind, bot, { class = "NONE", level = 4 }), nil, "too low")
        held = 9
        bench.equal(lesson.ready(mind, bot, { class = "NONE", level = 5 }), nil, "offering short")
        held = 10
        lesson.left(mind, bot, "enroll:5")
        bench.equal(lesson.ready(mind, bot, { class = "NONE", level = 5 }), nil, "not twice")
    end },
    { "a want the town could not meet does not send a member back from the gate it walked out to", function()
        local memo = {}
        local seen = { class = "NONE", level = 5 }
        local mind = {}
        function mind:recall(_, key)
            return key == "grows" and true or key == "lesson" and memo or nil
        end
        function mind:remember(_, _, value)
            memo = value
        end
        function mind:observe()
            return seen
        end
        local bot = {}
        function bot:item_count()
            return 10
        end
        bench.equal(lesson.ready(mind, bot, seen), "enroll:5", "wanted before walking out")
        lesson.depart(mind, bot)
        bench.equal(lesson.ready(mind, bot, seen), nil, "not again after walking out")
        seen.level = 6
        bench.equal(lesson.ready(mind, bot, seen), "enroll:6", "a new level wants again")
        lesson.depart(mind, bot)
        lesson.depart(mind, bot)
        bench.equal(memo.left, "enroll:6", "walking out twice keeps the want it left with")
    end },
    { "a spell taught away from the master names its own teacher", function()
        local taught, own = nil, nil
        for _, entry in ipairs(lesson.lessons("WARRIOR", 0)) do
            taught = entry.name == "선풍각" and entry or taught
            own    = entry.name == "신검합일" and entry or own
        end
        bench.equal(taught.npc, "혜천대사", "선풍각 is learned from its own teacher")
        bench.equal(taught.picks[1], "소림사선풍각전수", "with the teacher's own words")
        bench.equal(own.npc, nil, "a master's spell keeps the master")
    end },
}
