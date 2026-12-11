package.path  = "../../scripts/?.lua;" .. package.path
local ground  = require("crew.ground")
local hunting = require("crew.data.hunting")
local growth  = require("crew.data.growth")
local combat  = require("crew.data.combat")

local function cap(class, field, amount)
    local levels = growth[class]
    local level  = 1
    while levels[level + 1] ~= nil and levels[level + 1][field] <= amount do
        level = level + 1
    end
    if levels[level + 1] == nil then
        return nil
    end
    return ((levels[level + 1].exp - levels[level].exp) / 100.0 * combat.exp_limit + 1) // 1
end

local KNOWN = { "여우굴", "돼지굴", "자호굴", "사슴굴", "인형굴", "문어", "해마", "인어", "흉가", "닌자", "선녀", "도삭산", "선비족", "흉노족", "해골굴", "유령굴", "숲지대", "원숭이",
    "극지방", "설원", "산적굴", "쥐굴", "뱀굴", "곰굴", "호랑이굴", "도깨비굴", "용궁", "산속" }

local function family(name)
    for _, known in ipairs(KNOWN) do
        if name:find(known, 1, true) ~= nil then
            return known
        end
    end
    return nil
end

local function member(hp, mp, defense, spells, extra)
    local set = {}
    for _, name in ipairs(spells) do
        set[name] = true
    end
    local made = { max_hp = hp, max_mp = mp, defense = defense, spells = set }
    if set["헬파이어"] or set["태양의기원"] or set["생명의기원"] or set["신령의기원"] then
        made.cap = cap(set["헬파이어"] and "MAGE" or "POET", "mp", mp)
    else
        made.cap = cap("WARRIOR", "hp", hp)
    end
    for key, entry in pairs(extra or {}) do
        made[key] = entry
    end
    return made
end

local everywhere = setmetatable({}, {
    __index = function()
        return true
    end
})

local WARD = { "무장", "보호" }
local function with(base, more)
    local list = {}
    for _, name in ipairs(base) do
        list[#list + 1] = name
    end
    for _, name in ipairs(more) do
        list[#list + 1] = name
    end
    return list
end

local POET0 = with(WARD, { "태양의기원", "공력증강", "혼마술" })
local POET1 = with(WARD, { "생명의기원", "공력증강", "혼마술", "백호의희원" })
local POET2 = with(WARD, { "신령의기원", "공력증강", "혼마술", "백호의희원" })
local MAGE  = { "헬파이어", "공력증강", "저주", "태양의기원", "마비" }

local cases = {
    { "swing 60 hp 600 alone", "여우굴|돼지굴|자호굴", { member(600, 100, 0, {}, { swing = 60, bite = 50 }) } },
    { "swing 150 hp 2500 alone", "인형굴|문어", { member(2500, 300, -10, {}, { swing = 150, bite = 100 }) } },
    { "strike hp 5000 + poet 3000", "인형굴|문어|인어", { member(5000, 500, -20, { "건곤대나이" }), member(2000, 3000, 0, POET0) } },
    { "strike hp 7000 + poet 5000", "문어|해마", { member(7000, 600, -25, { "건곤대나이" }), member(3000, 5000, 0, POET0) } },
    { "strike hp 36000 + poet 20000", "흉가", { member(36000, 1500, -40, { "건곤대나이", "동귀어진" }), member(15000, 20000, -10, with(WARD, { "생명의기원", "공력증강", "혼마술" })) } },
    { "strike hp 80000 + poet 30000", "닌자|흉가", { member(80000, 1500, -45, { "백호참", "동귀어진" }), member(25000, 30000, -15, POET1) } },
    { "strike hp 150000 + poet 70000", "선녀", { member(150000, 1500, -50, { "백호참", "동귀어진" }), member(80000, 70000, -20, POET1) } },
    { "strike hp 540000 + poet 300000", "도삭산|선비", { member(540000, 1500, -60, { "백호참", "동귀어진", "어검술" }), member(250000, 300000, -40, POET2) } },
    { "strike hp 800000 + poet 600000", "선비족", { member(800000, 1500, -70, { "백호참", "동귀어진", "어검술", "쇄혼비무", "초혼비무", "포효검황" }), member(600000, 600000, -60, POET2) } },
    { "strike hp 1400000 + two poets 1000000", "흉노족", { member(1400000, 1516, -85, { "백호참", "동귀어진", "어검술", "쇄혼비무", "초혼비무", "포효검황" }), member(750000, 1000000, -72, POET2), member(750000, 1000000, -72, POET2) } },
    { "strike hp 1400000 + one poet 1000000", "흉노족|선비족", { member(1400000, 1516, -85, { "백호참", "동귀어진", "어검술", "쇄혼비무", "초혼비무", "포효검황" }), member(750000, 1000000, -72, POET2) } },
    { "mage mp 13000 alone", "해골굴|유령굴|문어", { member(8000, 13000, 0, MAGE) } },
    { "mage mp 30000 alone", "숲지대|원숭이|흉가", { member(30000, 30000, -10, MAGE) } },
    { "mage mp 65000 alone", "흉가|극지방|설원", { member(40000, 65000, -15, MAGE) } },
    { "mage mp 250000 alone", "산적굴", { member(150000, 250000, -30, MAGE) } },
    { "mage mp 900000 alone", "흉노족|선비족", { member(650000, 900000, -72, with(MAGE, { "삼매진화", "지폭지술" })) } },
    { "poet mp 3000 alone", "여우굴|돼지굴", { member(2000, 3000, 0, POET0) } },
}

local only = arg[1]
local probe = {}
if arg[2] ~= nil then
    for line in io.lines(arg[2]) do
        probe[#probe + 1] = line
    end
end
local hit = 0
for _, case in ipairs(cases) do
    if only == nil or case[1]:find(only, 1, true) then
        local crew  = ground.crew(case[3])
        local found = {}
        for _, bundle in ipairs(hunting.bundles) do
            local worth = ground.worth(bundle, crew)
            if worth ~= nil then
                found[#found + 1] = worth
            end
        end
        table.sort(found, function(a, b)
            return a.rate > b.rate
        end)
        local pick, place, near = nil, 0, nil
        local order = {}
        for _, worth in ipairs(found) do
            local name = family(worth.name)
            if name ~= nil and order[name] == nil then
                order[name]       = worth
                order[#order + 1] = name
                pick              = pick or worth
            end
        end
        local match = false
        for index, name in ipairs(order) do
            for want in case[2]:gmatch("[^|]+") do
                if near == nil and name:find(want, 1, true) ~= nil then
                    near, place = order[name], index
                end
            end
        end
        match = place == 1
        hit   = hit + (match and 1 or 0)
        for _, wanted in ipairs(probe) do
            for _, bundle in ipairs(hunting.bundles) do
                if bundle.name:find(wanted, 1, true) == 1 then
                    local worth = ground.worth(bundle, crew)
                    local floor = bundle.floors[1]
                    local text  = {}
                    for _, entry in ipairs(floor.mobs) do
                        local mob = hunting.mobs[entry.id]
                        text[#text + 1] = string.format("%sx%d hp=%d exp=%d dmg=%d def=%d spd=%d rezen=%d %s", mob.name, entry.count, mob.hp, mob.exp, mob.damage, mob.defense,
                            mob.speed, mob.rezen, mob.attack)
                    end
                    print(string.format("  >> %s floors=%d rank=%d dens=%.4f worth=%s %s", bundle.name, #bundle.floors, floor.rank, floor.density,
                        worth and string.format("rate=%.0f depth=%d lap=%.0f", worth.rate, worth.depth, worth.lap) or "nil", table.concat(text, " | ")))
                    break
                end
            end
        end
        print(string.format("%s %-40s want=%s mend=%.0f cap=%s place=%d of %d share=%.2f", match and "OK  " or "MISS", case[1], case[2], crew.mend, tostring(case[3][1].cap), place,
            #order,
            near ~= nil and pick ~= nil and near.rate / pick.rate or 0))
        local line = {}
        for index = 1, math.min(8, #order) do
            line[#line + 1] = string.format("%s %.0f", order[index], order[order[index]].rate)
        end
        print("     known: " .. table.concat(line, ", "))
        local seen, shown = {}, 0
        for _, worth in ipairs(found) do
            local family = worth.name:gsub("[%d%-%(%)%.]+.*$", "")
            if seen[family] == nil and shown < 4 then
                seen[family] = true
                shown        = shown + 1
                print(string.format("       %-24s rate=%10.0f depth=%d rank=%d lap=%.0f", worth.name, worth.rate, worth.depth, worth.rank, worth.lap))
            end
        end
    end
end
print(string.format("matched %d of %d", hit, #cases))
