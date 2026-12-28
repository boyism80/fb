local bench    = require("test.bench")
local tactics  = require("crew.tactics")
local hands    = require("crew.hands")
local legs     = require("crew.legs")
local field    = require("crew.field")
local magic    = require("crew.data.spells")
local supplies = require("crew.data.items")
local rain     = require("crew.rain")

local function trio()
    local crew = bench.crew()
    local lead = bench.join(crew, "lead", "warrior4", 10, 10)
    local mend = bench.join(crew, "mend", "poet4", 10, 13)
    local more = bench.join(crew, "more", "poet4", 12, 13)
    return crew, lead, mend, more
end

local function warded(crew)
    for _, order in pairs(crew.orders) do
        for _, boon in ipairs(order.boons or {}) do
            for _, member in pairs(crew.members) do
                member.buffs[boon.spell] = crew.now + 100000
            end
        end
    end
end

return {
    { "an area skill paid with mana is worth no more to a caster that heals up, and one paid with health is", function()
        local tactics = require("crew.tactics")
        local spells  = require("crew.data.spells").spells
        local crew    = bench.crew(21, 21)
        local me      = bench.join(crew, "self", "mage4", 10, 10, { hp = 100 })
        bench.mob(crew, 1, 10, 8)
        bench.ready(crew)
        bench.equal(tactics.scaled(crew, spells["지폭지술"].damage, me)(me.max_hp), 1, "paid with mana")
        bench.equal(tactics.scaled(crew, function(body) return body.hp end, me)(200), 2, "paid with health")
        crew.mobs[1].hp = 100
        bench.equal(tactics.scaled(crew, function(body) return body.hp end, me)(me.max_hp), 1, "no more than the mob has")
    end },
    { "a mob facing a member strikes it with a skill at its front though it hunts another", function()
        local tactics = require("crew.tactics")
        local field   = require("crew.field")
        local hunting = require("crew.data.hunting")
        local id, kind
        for each, one in pairs(hunting.mobs) do
            for _, skill in ipairs(one.skills or {}) do
                if skill.shape == "front" and skill.chance > 0 and (id == nil or each < id) then
                    id, kind = each, one
                end
            end
        end
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 7)
        local mend = bench.join(crew, "mend", "poet4", 10, 11)
        local mob  = bench.mob(crew, 1, 10, 10)
        mob.id, mob.aims = id, "lead"
        bench.ready(crew)
        mob.id, mob.aims, mob.face = id, "lead", 1
        bench.equal(tactics.fronted(crew, mob, mend), 0, "it looks the other way")
        bench.equal(#tactics.swings(crew, mend, crew.now + 5000), 0, "nor does it swing at the healer")
        mob.face = 3
        local odds = tactics.fronted(crew, mob, mend)
        bench.equal(odds > 0 and odds <= 1, true, "it looks at the healer")
        bench.equal(tactics.swings(crew, mend, crew.now + 5000)[1].odds, odds, "as likely as it casts")
        for _, skill in ipairs(kind.skills) do
            mob.chants = mob.chants or {}
            if skill.effect ~= nil then
                mob.chants[skill.effect] = { at = crew.now }
            end
        end
        mob.period, mob.acted = 1, crew.now
        bench.equal(tactics.fronted(crew, mob, mend) < odds, true, "not again so soon")
        mob.id = nil
        bench.equal(tactics.fronted(crew, mob, mend), 0, "an unknown kind")
        bench.equal(lead.dead == true, false, "alive")
    end },
    { "a warrior that swings and knows only a small heal fights beside the lead instead of following it", function()
        local crew = bench.crew()
        bench.join(crew, "big", "warrior4", 10, 10, { max_hp = 900, hp = 900, swing = 342, spells = { ["대지의기원"] = true } })
        bench.join(crew, "small", "warrior4", 11, 10, { max_hp = 800, hp = 800, swing = 342, spells = { ["대지의기원"] = true } })
        bench.ready(crew)
        bench.equal(crew.lead, "big", "the stronger leads")
        bench.mob(crew, 1, 14, 10, { damage = 1, hp = 100000, max_hp = 100000 })
        bench.ready(crew)
        local small = crew.members.small
        bench.equal(legs.run(crew, small, crew.orders.small), 2, "the other warrior closes in")
        crew.mobs[1].x = 12
        small.casting  = crew.now + crew.beat
        bench.ready(crew)
        bench.equal(hands.act(crew, small, crew.orders.small).kind, "swing", "and swings")
    end },
    { "every member takes the lead the chief names, even one that counts itself stronger", function()
        local crew = bench.crew()
        bench.join(crew, "big", "warrior4", 10, 10, { max_hp = 900, hp = 900 })
        bench.join(crew, "small", "warrior4", 11, 10, { max_hp = 800, hp = 800 })
        bench.ready(crew)
        bench.equal(crew.lead, "big", "the stronger leads on its own count")
        crew.dictated = "small"
        crew.assigned = false
        bench.ready(crew)
        bench.equal(crew.lead, "small", "the chief's lead")
        crew.dictated = "gone"
        crew.assigned = false
        bench.ready(crew)
        bench.equal(crew.lead, "big", "a named lead not in the crew is ignored")
    end },
    { "the wait on a member's own area paralysis does not hold it, a paralysis laid on it does", function()
        local crew = bench.crew()
        local mage = bench.join(crew, "mage", "mage4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 13)
        bench.mob(crew, 1, 14, 10)
        mage.buffs["만파지독"] = crew.now + 60000
        mend.buffs["만파지독"] = crew.now + 7000
        bench.ready(crew)
        bench.equal(mage.held, 0, "its own wait")
        bench.equal(mend.held, crew.now + 7000, "laid on it")
    end },
    { "a ward about to run out does not soften the blow a member counts on", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        local bare = crew.orders.lead.blow
        warded(crew)
        bench.ready(crew)
        local soft = crew.orders.lead.blow
        assert(soft < bare, "the wards soften the blow")
        for _, order in pairs(crew.orders) do
            for _, boon in ipairs(order.boons or {}) do
                lead.buffs[boon.spell] = crew.now + crew.pace * crew.horizon
            end
        end
        bench.ready(crew)
        bench.equal(crew.orders.lead.blow, bare, "wards that end within the window")
    end },
    { "a member boxed by walls on two sides is struck by the two mobs beside it, not by the ones still coming", function()
        local function boxed(walls, coming)
            local crew = bench.crew(21, 21, walls)
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            bench.mob(crew, 1, 9, 10)
            bench.mob(crew, 2, 10, 11)
            for index = 1, coming do
                bench.mob(crew, 10 + index, 5 + index, 13)
            end
            bench.ready(crew)
            local order = crew.orders.lead
            local hits  = crew.pace * crew.horizon // 750
            return tactics.lasts(crew, lead, order, math.floor(order.blow * hits * 3), 1)
        end
        local shut = { { 10, 9 }, { 11, 10 } }
        assert(boxed(shut, 0) < math.huge, "the two beside alone bring it down within the window")
        bench.equal(boxed(shut, 10), boxed(shut, 0), "ten more coming add nothing while both open sides are held")
        assert(boxed({}, 10) < boxed({}, 0), "on open ground the coming mobs take the free sides")
    end },
    { "each mob beside a member strikes with its own damage, not with that of the strongest", function()
        local function left(weak, away)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            bench.mob(crew, 1, 9, 10, { damage = 4000 })
            bench.mob(crew, 2, away and 2 or 11, away and 2 or 10, { damage = weak, aims = away and "none" or nil })
            bench.ready(crew)
            local order     = crew.orders.lead
            local _, lowest = tactics.lasts(crew, lead, order, order.blow * 1000, nil, nil, true)
            return order.blow * 1000 - lowest
        end
        local alone, equal, half = left(4000, true), left(4000), left(2000)
        assert(equal > alone, "a second mob costs more")
        assert(math.abs(equal - half - (half - alone)) <= 1, "one half as strong costs half as much: " .. alone .. " " .. half .. " " .. equal)
    end },
    { "a mob close in a straight line but a long walk away behind a wall is no threat", function()
        local function scene(walls)
            local crew = bench.crew(21, 21, walls)
            local lead = bench.join(crew, "lead", "mage99", 10, 10)
            bench.mob(crew, 1, 13, 10, { damage = 400 })
            bench.ready(crew)
            return tactics.menace(crew, crew.mobs[1], lead, {}), tactics.due(crew, lead, crew.orders.lead, 0)
        end
        local wall = {}
        for y = 2, 18 do
            wall[#wall + 1] = { 12, y }
        end
        local open, soon = scene({})
        assert(open > 0, "on open ground it is about to hit")
        assert(soon ~= nil, "and hp is readied for it")
        local shut, late = scene(wall)
        bench.equal(shut, 0, "behind the wall it is not")
        bench.equal(late, nil, "and nothing is readied")
    end },
    { "a tile no walk joins to a living member is out of the fight", function()
        local walls = {}
        for _, at in ipairs({ { 15, 14 }, { 16, 14 }, { 17, 14 }, { 15, 15 }, { 17, 15 }, { 15, 16 }, { 16, 16 }, { 17, 16 } }) do
            walls[#walls + 1] = at
        end
        local crew = bench.crew(21, 21, walls)
        local lead = bench.join(crew, "lead", "warrior4", 14, 15)
        bench.equal(tactics.reached(crew, 16, 15), false, "walled in")
        bench.equal(tactics.reached(crew, 12, 15), true, "open ground")
        lead.dead = true
        bench.equal(tactics.reached(crew, 16, 15), true, "nobody left to compare with")
    end },
    { "roles come from spells: the striker leads and the healers tend", function()
        local crew = trio()
        bench.ready(crew)
        bench.equal(crew.lead, "lead", "lead")
        bench.equal(#crew.menders, 2, "menders")
        bench.equal(crew.orders.lead.legs, "engage", "lead legs")
        bench.equal(crew.orders.mend.legs, "follow", "healer legs")
        bench.equal(crew.orders.mend.steady.spell, "봉황의기원", "steady heal")
        bench.equal(crew.orders.mend.burst.spell, "백호의희원", "big heal")
        bench.equal(crew.orders.mend.guard.spell, "금강불체", "guard")
    end },
    { "a member keeps its strike and its heals whether it leads or not", function()
        local crew = bench.crew()
        bench.join(crew, "first", "knight", 10, 10)
        bench.join(crew, "second", "knight", 10, 13)
        bench.join(crew, "mend", "poet4", 12, 13)
        bench.ready(crew)
        local name = crew.lead == "first" and "second" or "first"
        local both = crew.orders[name]
        bench.equal(both.strike ~= nil and both.steady ~= nil, true, "the member off the lead keeps both")
        local listed = false
        for _, mender in ipairs(crew.menders) do
            listed = listed or mender == name
        end
        bench.equal(listed, true, "a member with a heal is a mender")
        bench.equal(#both.wards, 3, "it wards the whole crew")
        bench.equal(crew.orders.mend.guard ~= nil, true, "the plain healer is unchanged")
    end },
    { "a member off the lead with a strike and a heal closes in on blows it stands and keeps off blows it does not", function()
        local function step(damage)
            local crew = bench.crew()
            bench.join(crew, "first", "knight", 10, 10, { swing = 20000 })
            bench.join(crew, "second", "knight", 10, 13, { swing = 20000 })
            bench.join(crew, "mend", "poet4", 12, 13)
            bench.mob(crew, 1, 8, 14, { damage = damage, period = 1000 })
            bench.ready(crew)
            local me   = crew.members[crew.lead == "first" and "second" or "first"]
            local mob  = crew.mobs[1]
            local face = legs.run(crew, me, crew.orders[me.name])
            local x, y = me.x + (face and field.DX[face] or 0), me.y + (face and field.DY[face] or 0)
            return math.abs(mob.x - x) + math.abs(mob.y - y) - math.abs(mob.x - me.x) - math.abs(mob.y - me.y)
        end
        bench.equal(step(10) < 0, true, "closes in on weak blows")
        bench.equal(step(100000000) < 0, false, "not on blows that kill")
    end },
    { "of an old strike and the one that replaces it the new one is used", function()
        local crew, lead = trio()
        lead.spells["건곤대나이"] = true
        bench.ready(crew)
        bench.equal(crew.orders.lead.strike.spell, "백호참", "strike")
    end },
    { "armor soaks more as defense falls", function()
        assert(tactics.soak(100000, -80) < tactics.soak(100000, -70), "lower defense must soak more")
        assert(tactics.soak(100000, 0) > tactics.soak(100000, -70), "no armor must hurt more")
    end },
    { "wards on a member lower the blow it expects", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 3, 3)
        bench.ready(crew)
        local bare = crew.orders.lead.blow
        lead.buffs["보호"] = crew.now + 100000
        lead.buffs["무장"] = crew.now + 100000
        tactics.review(crew)
        assert(crew.orders.lead.blow < bare * 0.6, string.format("blow %d of %d", crew.orders.lead.blow, bare))
    end },
    { "under a healer's aura a blow counts double", function()
        local crew, lead, mend = trio()
        mend.spells["파력무참"] = true
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        local bare = crew.orders.lead.blow
        mend.buffs["파력무참"] = crew.now + 45000
        bench.ready(crew)
        bench.equal(crew.orders.lead.blow, 2 * bare, "blow")
        bench.equal(crew.orders.lead.strike.floor, 8 * bare, "strike floor")
    end },
    { "a pressed member near death is the first to heal", function()
        local crew, lead, mend, more = trio()
        more.hp = 30000
        bench.mob(crew, 1, 12, 14)
        bench.ready(crew)
        bench.equal(more.pressed, 1, "pressed")
        assert(more.peril < lead.peril and more.peril < mend.peril, "peril order")
    end },
    { "with no one pressed the lead is healed before a healer", function()
        local crew, lead, mend = trio()
        bench.ready(crew)
        assert(lead.peril < mend.peril, "lead first")
    end },
    { "a healer nothing hits comes after a lead in danger and before a lead that is not, only under two blows", function()
        local crew, lead, mend = trio()
        bench.ready(crew)
        mend.hp = crew.orders.mend.reserve
        bench.ready(crew)
        assert(mend.peril < lead.peril, "healer under two blows after a safe lead")
        mend.hp = crew.orders.mend.reserve + 1
        bench.ready(crew)
        assert(lead.peril < mend.peril, "healer over two blows before the lead")
    end },
    { "a parched healer pours what it has left into the lead, drinks up to its charge and charges", function()
        local crew, lead, mend = trio()
        mend.stock["동동주"] = 1
        bench.ready(crew)
        lead.mp = 0
        mend.mp = supplies["동동주"].mp
        warded(crew)
        tactics.review(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell, "공력주입", "pours first")
        bench.equal(action.target, "lead", "into the lead")
        mend.mp, lead.mp = 0, lead.max_mp
        tactics.review(crew)
        action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.item, "동동주", "drinks")
        mend.mp = mend.mp + supplies["동동주"].mp
        action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell, "공력증강", "charges")
    end },
    { "a healer at its hp floor heals a wounded striker before it tops up its mana, and tops up once nobody waits or a heal is out of reach", function()
        local crew, lead, mend = trio()
        mend.stock["동동주"] = 1
        bench.ready(crew)
        mend.ready["백호의희원"] = math.huge
        local order = crew.orders.mend
        local heal  = order.steady.hp
        local floor = order.charge.floor
        local function chosen(hp, mp)
            lead.hp, mend.hp, mend.mp, mend.bottled = hp, floor, mp, nil
            warded(crew)
            tactics.review(crew)
            local action = hands.act(crew, mend, crew.orders.mend)
            return action ~= nil and action.spell
        end
        bench.equal(chosen(lead.max_hp - 2 * heal, mend.max_mp * 9 // 10), order.steady.spell, "heals the striker")
        bench.equal(chosen(lead.max_hp, mend.max_mp * 9 // 10), order.charge.spell, "nobody waits")
        bench.equal(chosen(lead.max_hp - 2 * heal, order.steady.mp - 1), order.charge.spell, "no mana for a heal")
    end },
    { "a healer one far skill would fell heals itself once although the mob is nearer the striker, then heals the striker", function()
        local crew, lead, mend = trio()
        local mob = bench.mob(crew, 1, 10, 4, { id = 1144 })
        bench.ready(crew)
        mend.ready["백호의희원"] = math.huge
        local order = crew.orders.mend
        local function chosen(hp, id)
            lead.hp, mend.hp, mob.id = lead.max_hp - 2 * order.steady.hp, hp, id
            warded(crew)
            tactics.review(crew)
            local action = hands.act(crew, mend, crew.orders.mend)
            return action ~= nil and action.spell == order.steady.spell and action.target or nil
        end
        bench.equal(chosen(order.charge.floor, 1144), mend.name, "a skill can reach it")
        bench.equal(chosen(order.charge.floor + order.steady.hp, 1144), lead.name, "it outlasts the skill")
        bench.equal(chosen(order.charge.floor, nil), lead.name, "no skill to fear")
    end },
    { "a healer the striker waits on pours only when the drinks it saves are worth the heals it gives up", function()
        local crew, lead, mend = trio()
        mend.stock["동동주"] = 1
        bench.ready(crew)
        local order = crew.orders.mend
        lead.hp     = lead.max_hp - 2 * order.steady.hp
        mend.hp     = order.charge.floor
        mend.mp     = mend.max_mp // 2
        warded(crew)
        tactics.review(crew)
        lead.mp, lead.dry            = 0, false
        crew.powers[lead.name].total = 1e12
        bench.equal(hands.pours(crew, mend, order), lead.name, "a striker whose turns are dear")
        crew.powers[lead.name].total = 0
        bench.equal(hands.pours(crew, mend, order), nil, "a striker whose turns are cheap")
        lead.hp = lead.max_hp
        bench.equal(hands.pours(crew, mend, order), lead.name, "nobody waits for a heal")
    end },
    { "a healer with no drink to start its charge again does not pour", function()
        local crew, lead, mend = trio()
        bench.ready(crew)
        lead.mp = 0
        mend.mp = crew.orders.mend.charge.mp
        warded(crew)
        tactics.review(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell, "공력증강", "charges")
    end },
    { "a full healer does not charge and a thirsty one does", function()
        local crew, _, mend = trio()
        bench.ready(crew)
        local charge = crew.orders.mend.charge
        bench.equal(tactics.parched(mend, charge, tactics.urge(crew, mend, charge)), false, "full")
        mend.mp = 0
        bench.equal(tactics.parched(mend, charge, tactics.urge(crew, mend, charge)), true, "empty")
        mend.hp = charge.floor + 1
        bench.equal(tactics.parched(mend, charge, 1), true, "the charge leaves its floor, so an empty bar charges at any hp")
        mend.mp = mend.max_mp - 1
        mend.hp = mend.max_hp
        bench.equal(tactics.parched(mend, charge, 1), false, "a bar short of one point is not worth the hp")
    end },
    { "a parched healer with mobs beside it guards before it pours or charges", function()
        local crew, lead, mend = trio()
        mend.stock["동동주"] = 1
        bench.mob(crew, 1, 9, 13)
        bench.mob(crew, 2, 11, 13)
        bench.ready(crew)
        lead.mp = 0
        mend.mp = crew.orders.mend.guard.mp
        warded(crew)
        tactics.review(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell, crew.orders.mend.guard.spell, "guards")
    end },
    { "the big heal goes to one healer at a time", function()
        local crew = trio()
        bench.ready(crew)
        bench.equal(crew.burst, "mend", "first turn")
        crew.members.mend.ready["백호의희원"] = crew.now + 5000
        tactics.review(crew)
        bench.equal(crew.burst, "more", "next turn")
    end },
    { "a fallen striker is raised by the nearest healer with the mana, and nobody retreats", function()
        local crew, lead = trio()
        lead.dead        = true
        bench.ready(crew)
        bench.equal(crew.rising.lead, "mend", "raiser")
        bench.equal(crew.raises.mend, "lead", "raises")
        bench.equal(crew.orders.mend.retreat, false, "retreat")
    end },
    { "a fallen healer with its own raise and the mana raises itself", function()
        local crew, _, mend = trio()
        mend.dead           = true
        bench.ready(crew)
        bench.equal(crew.rising.mend, "mend", "raiser")
    end },
    { "a fallen healer that is not on the hunt is raised by the living one, and by itself only when nobody else can", function()
        local crew, _, mend, more = trio()
        mend.dead, mend.hp        = true, 0
        mend.idle                 = true
        bench.ready(crew)
        bench.equal(crew.rising.mend, "more", "raiser")
        bench.equal(crew.raises.more, "mend", "raises")
        more.mp, more.dry = 0, true
        more.spells["공력증강"] = nil
        bench.ready(crew)
        bench.equal(crew.rising.mend, "mend", "nobody else")
    end },
    { "a fallen healer that does not get up is raised by the living one too, after the bodies that cannot rise", function()
        local crew, lead, mend, more = trio()
        mend.dead, mend.hp           = true, 0
        bench.ready(crew)
        bench.equal(crew.raises.more, nil, "it gets up at once")
        crew.now = crew.now + crew.beat * 3
        bench.ready(crew)
        bench.equal(crew.rising.mend, "mend", "it may still rise")
        bench.equal(crew.raises.more, "mend", "but it had its time")
        lead.dead, lead.hp = true, 0
        bench.ready(crew)
        bench.equal(crew.raises.more, "lead", "the striker first")
        lead.dead, lead.hp, mend.dead, mend.hp = false, lead.max_hp, false, mend.max_hp
        bench.ready(crew)
        mend.dead, mend.hp = true, 0
        bench.ready(crew)
        bench.equal(crew.raises.more, nil, "the time starts anew with each fall")
        bench.mob(crew, 1, 10, 14, { acted = crew.now - 700 })
        bench.ready(crew)
        bench.equal(crew.raises.more, "mend", "held down by a mob")
    end },
    { "a fallen member that left the floor is not raised and breaks the crew", function()
        local crew, lead = trio()
        lead.dead, lead.away = true, true
        bench.ready(crew)
        bench.equal(crew.rising.lead, nil, "raiser")
        bench.equal(crew.orders.mend.retreat, true, "retreat")
    end },
    { "a member that must retreat goes back by its return means and walks out only with none", function()
        local crew, lead = trio()
        lead.dead, lead.away = true, true
        crew.members.mend.scrolls = { ["노란비서"] = 1 }
        bench.ready(crew)
        bench.equal(crew.orders.mend.recall ~= nil and crew.orders.mend.recall.item, "노란비서", "scroll")
        bench.equal(crew.orders.mend.modes[1] ~= "retreat", true, "no walk")
        crew.members.mend.scrolls = {}
        bench.ready(crew)
        bench.equal(crew.orders.mend.recall, nil, "nothing to go back by")
        bench.equal(crew.orders.mend.modes[1], "retreat", "walks")
    end },
    { "sustain counts the faces the crew's heals can cover", function()
        local crew = trio()
        bench.mob(crew, 1, 3, 3)
        bench.ready(crew)
        assert(crew.orders.lead.sustain >= 1, "sustain " .. tostring(crew.orders.lead.sustain))
        crew.members.mend.dead = true
        crew.members.more.dead = true
        tactics.review(crew)
        bench.equal(crew.orders.lead.sustain, -1, "sustain without healers")
    end },
    { "a sweep counts the mobs on its tiles for its best facing", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.mob(crew, 1, 11, 10)
        bench.mob(crew, 2, 12, 9)
        bench.mob(crew, 3, 12, 11)
        bench.mob(crew, 4, 10, 9)
        bench.ready(crew)
        local angle = tactics.angle(crew, crew.orders.lead.sweeps[2], lead.x, lead.y)
        bench.equal(angle.hits, 3, "hits")
        bench.equal(angle.face, 2, "face")
    end },
    { "a member leaving the ground goes back by the return spell when it has the mana, else by a return scroll, else walks", function()
        local crew, lead = trio()
        lead.spells["귀환"] = true
        lead.mp = 30
        lead.scrolls = { ["노란비서"] = 3 }
        bench.equal(tactics.recall(lead).spell, "귀환", "spell")
        lead.mp = 29
        bench.equal(tactics.recall(lead).item, "노란비서", "scroll")
        lead.scrolls = {}
        bench.equal(tactics.recall(lead), nil, "walk")
    end },
    { "a member keeps back what its return spell needs: the held mana counts for the spell, and a kept sip is drunk first", function()
        local crew, lead = trio()
        lead.spells["귀환"] = true
        lead.scrolls = {}
        lead.mp, lead.stash = 0, 30
        bench.ready(crew)
        bench.equal(lead.stash, 30, "the review keeps it")
        bench.equal(tactics.recall(lead).spell, "귀환", "held mana")
        lead.stash, lead.reserve = 0, "동동주"
        local first = tactics.recall(lead)
        bench.equal(first.kind == "drink" and first.item, "동동주", "the kept sip")
        bench.equal(first.recall, nil, "not yet gone")
        lead.mp = 30
        bench.equal(tactics.recall(lead).spell, "귀환", "then the spell")
    end },
    { "a crew that decided to leave the floor keeps leaving when a mob shows up or a mate is already gone, but not past a fallen mate", function()
        local crew   = bench.crew(21, 21, nil, { { 0, 10, false }, { 20, 10 } })
        local lead   = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend   = bench.join(crew, "mend", "poet4", 10, 13)
        crew.entered = crew.now - 1000
        mend.short   = true
        bench.ready(crew)
        bench.equal(crew.leaving, "supply", "decided")
        mend.short, mend.elsewhere, lead.pressed = nil, 0, 1
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(crew.leaving, "supply", "kept")
        mend.dead = true
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "a fallen mate holds the crew")
        mend.dead = false
        bench.ready(crew)
        bench.equal(crew.leaving, "supply", "and it leaves again")
        crew.entered = crew.now
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "a new floor starts over")
    end },
    { "a crew does not leave for supplies over a mate whose bag emptied as it fell, before its death is told", function()
        local crew   = bench.crew(21, 21, nil, { { 0, 10, false }, { 20, 10 } })
        local lead   = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 13)
        crew.entered = crew.now - 1000
        local whole  = lead.hp
        lead.hp, lead.short = 0, true
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "no hp left, not yet told dead")
        lead.dead = true
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "dead")
        lead.dead, lead.hp, lead.short = false, whole, nil
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "raised with its things back")
        lead.short = true
        bench.ready(crew)
        bench.equal(crew.leaving, "supply", "raised without them")
    end },
    { "a crew with a mate out of supplies walks out instead of on to the next floor", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10, false, 7 }, { 20, 10 } })
        bench.join(crew, "lead", "warrior4", 10, 10)
        local mend  = bench.join(crew, "mend", "poet4", 12, 10)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        bench.ready(crew)
        bench.equal(crew.advance, true, "marches while stocked")
        mend.short = true
        bench.ready(crew)
        bench.equal(crew.advance, false, "no further in")
        bench.equal(crew.leaving, "supply", "out for supplies")
    end },
    { "a crew heads for the next floor with mobs in sight only when that way leads to a mate's things", function()
        local crew = trio()
        bench.mob(crew, 1, 12, 10)
        crew.onward = { map = 2, target = 5 }
        bench.ready(crew)
        bench.equal(crew.urge, false, "hunts first")
        crew.graves = { [5] = true }
        bench.ready(crew)
        bench.equal(crew.urge, true, "goes on")
    end },
    { "a member goes back to town only once every member beside it has posted that it leaves too", function()
        local crew, lead, mend, more = trio()
        crew.entered = crew.now - 1000
        bench.equal(tactics.agreed(crew, lead), false, "none")
        mend.told = { why = "lap", at = crew.now }
        bench.equal(tactics.agreed(crew, lead), false, "one")
        more.out = true
        bench.equal(tactics.agreed(crew, lead), true, "rest out")
        mend.told = { why = "lap", at = crew.now - 2000 }
        bench.equal(tactics.agreed(crew, lead), false, "old post")
    end },
    { "a lead lying dead on another floor still has a raiser, so no member retreats", function()
        local crew, lead, mend = trio()
        mend.spells["부활"] = true
        bench.ready(crew)
        lead.dead, lead.elsewhere = true, 245
        bench.ready(crew)
        bench.equal(crew.rising.lead, "mend", "the healer is its raiser")
        bench.equal(crew.orders.mend.retreat, false, "no retreat")
        bench.equal(hands.run(crew, mend, crew.orders.mend) == nil or hands.run(crew, mend, crew.orders.mend).spell ~= "부활", true, "no cast at a body it is not beside")
        lead.elsewhere, lead.away = nil, true
        bench.ready(crew)
        bench.equal(crew.orders.mend.retreat, true, "a lead gone from the hunt is given up")
    end },
    { "a raise still within reach by a drink and a charge keeps a fallen member waiting and the crew fighting", function()
        local crew, lead, mend, more = trio()
        mend.spells["부활"], more.spells["부활"] = true, nil
        mend.mp, mend.stock = 0, { ["동동주"] = 1 }
        lead.dead = true
        bench.mob(crew, 1, 11, 13)
        bench.ready(crew)
        bench.equal(crew.raisable, true, "raisable")
        bench.equal(crew.rising.lead, "mend", "raiser")
        bench.equal(crew.orders.more.retreat, false, "no retreat")
        mend.stock = {}
        bench.ready(crew)
        bench.equal(crew.raisable, false, "nothing to refill by")
        bench.equal(crew.orders.more.retreat, true, "the crew leaves")
    end },
    { "a crew lying dead whole waits for the healer that can raise itself and then the others, and for no other", function()
        local function wiped(mana, change)
            local crew, lead, mend, more = trio()
            local raise                  = magic.spells["부활"].mp
            mend.spells["부활"]          = true
            for _, member in ipairs({ lead, mend, more }) do
                member.dead, member.hp, member.dry = true, 0, true
            end
            mend.mp, more.mp = mana * raise, 0
            for key, value in pairs(change or {}) do
                mend[key] = value
            end
            bench.ready(crew)
            return crew, lead, mend
        end
        local crew = wiped(2)
        bench.equal(crew.rising.mend, "mend", "the healer raises itself")
        bench.equal(crew.rising.lead, "mend", "and the striker waits for it")
        bench.equal(crew.rising.more, "mend", "and the other healer too")
        bench.equal(crew.orders.lead.retreat, false, "nobody leaves")
        crew = wiped(1)
        bench.equal(crew.rising.mend, "mend", "one raise is enough for itself")
        bench.equal(crew.rising.lead, nil, "but with nothing to refill by the striker goes to the shrine")
        crew = wiped(1, { buried = { x = 9, y = 9 } })
        bench.equal(crew.rising.lead, "mend", "drinks in the corpse refill it")
        crew = wiped(0, { buried = { x = 9, y = 9 } })
        bench.equal(crew.rising.mend, nil, "no mana, no raise")
        bench.equal(crew.rising.lead, nil, "and nobody waits")
        crew = wiped(2, { away = true })
        bench.equal(crew.rising.lead, nil, "a healer that is gone is not waited for")
        crew = wiped(2, { parted = true })
        bench.equal(crew.rising.lead, nil, "nor one that left the group")
        crew = wiped(2, { elsewhere = 245 })
        bench.equal(crew.rising.lead, "mend", "one on a floor of the hunt is")
    end },
    { "a ghost waits for a ghost no longer than its own patience, and for a living healer without end", function()
        local crew, lead, mend = trio()
        local raise            = magic.spells["부활"].mp
        mend.spells["부활"]    = true
        for _, member in pairs(crew.members) do
            member.dead, member.hp, member.dry = true, 0, true
        end
        mend.mp       = 2 * raise
        lead.patience = crew.now + 1000
        bench.ready(crew)
        bench.equal(crew.rising.lead, "mend", "still waits")
        crew.now = crew.now + 1000
        bench.ready(crew)
        bench.equal(crew.rising.lead, nil, "goes to the shrine")
        bench.equal(crew.rising.mend, "mend", "the healer has its own patience")
        mend.patience = crew.now
        bench.ready(crew)
        bench.equal(crew.rising.mend, nil, "and goes too when it is over")
        mend.dead, mend.hp = false, 50
        bench.ready(crew)
        bench.equal(crew.rising.lead, "mend", "a healer on its feet is waited for")
    end },
    { "a living healer raises before a ghost does, and one just risen without mana is given the time to reach its corpse", function()
        local crew, lead, mend, more           = trio()
        mend.spells["부활"], more.spells["부활"] = true, true
        lead.dead, mend.dead                   = true, true
        lead.hp, mend.hp                       = 0, 0
        bench.ready(crew)
        bench.equal(crew.rising.lead, "more", "the living one")
        more.dead, more.hp, more.mp, more.dry = true, 0, 0, true
        mend.dead, mend.hp, mend.mp, mend.dry = false, 50, 0, true
        bench.ready(crew)
        bench.equal(crew.rising.lead, nil, "nothing left to refill by")
        mend.buried, crew.fled = { x = 10, y = 9 }, nil
        bench.ready(crew)
        bench.equal(crew.rising.lead, "mend", "its drinks lie in reach")
        bench.equal(crew.orders.mend.retreat, false, "so it does not leave")
    end },
    { "of the healers that can raise, the one with mana at hand and the most room does it, and two bodies go to two healers", function()
        local crew, lead, mend, more = trio()
        local last                   = bench.join(crew, "last", "poet4", 8, 13)
        lead.dead                    = true
        more.mp, more.stock          = 0, { ["동동주"] = 1 }
        bench.ready(crew)
        bench.equal(crew.rising.lead ~= "more", true, "not the one that must refill first")
        more.mp   = more.max_mp
        mend.dead = true
        mend.mp   = 0
        bench.ready(crew)
        bench.equal(crew.rising.mend ~= nil and crew.rising.lead ~= nil and crew.rising.mend ~= crew.rising.lead, true, "one body each")
    end },
    { "without a raise a boxed in member flees when the next blows before a recall would fell it, or when heals fall behind and it cannot fell the mobs striking it first", function()
        local function fled(mobs, change, kind, rate, waiting, whole)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior63", 10, 10)
            local mend = bench.join(crew, "mend", "poet63", 10, 14, { mp = 0 })
            for index = 1, mobs do
                local mob = bench.mob(crew, index, 10 + ({ 1, -1, 0, 0 })[index], 10 + ({ 0, 0, 1, -1 })[index], kind)
                mob.acted = crew.now - mob.period + 50
            end
            if waiting ~= nil then
                bench.mob(crew, 9, 15, 15, waiting)
            end
            for key, value in pairs(change or {}) do
                mend[key] = value
            end
            if rate ~= nil then
                crew.harm, crew.fought = (whole or rate) * 1000, 1000
                crew.toiled, crew.toil = rate * 1000, 1000
            end
            bench.ready(crew)
            return crew.fled ~= nil and crew.fled.why or nil, crew.orders.mend.retreat
        end
        local weak, frail = { damage = 300 }, { damage = 300, hp = 10, max_hp = 10 }
        local why, follows = fled(4)
        bench.equal(why, "peril", "the blows before a recall lands would fell it")
        bench.equal(follows, true, "the healer leaves with it")
        bench.equal(fled(3), nil, "a tile to step away to")
        bench.equal(fled(3, { x = 10, y = 9 }), nil, "a crew mate on the last tile steps aside")
        bench.equal(fled(0), nil, "no mob beside it")
        bench.equal(fled(4, { mp = 100000, max_mp = 100000 }, weak, 0.001), nil, "the healer outheals weak blows")
        bench.equal(fled(4, { spells = {} }, weak), nil, "with no kill pace known yet only the last guard holds")
        bench.equal(fled(4, { spells = {} }, weak, 0.001), "peril", "weak blows with no heal coming and a slow kill")
        bench.equal(fled(4, { spells = {} }, frail, 1), nil, "it fells the mobs before they fell it")
        bench.equal(fled(4, { spells = {} }, frail, 1, {}), nil, "a mob waiting behind them is weighed when it comes")
        bench.equal(fled(4, { spells = {} }, frail, 1, nil, 0.001), nil, "time spent gathering for a blast does not slow the kill pace")
        bench.equal(fled(4, nil, { id = 2 }), nil, "mobs that never strike only stand in the way")
        bench.equal(fled(4, nil, { id = 300 }), nil, "mobs that strike back are harmless until someone strikes them")
        bench.equal(fled(4, nil, { id = 300, dealt = { lead = 1 } }), "peril", "mobs it struck strike back")
        bench.equal(fled(4, nil, { dealt = { mend = 1 } }), nil, "mobs held by a crew mate strike that mate")
    end },
    { "a member shut in with its mate counts the mob kept from its mate and flees at the blows that would fell it", function()
        local function scene(hp, mana, change)
            local crew = bench.crew()
            local mate = bench.join(crew, "mate", "warrior63pre", 9, 0, { mp = mana })
            local lead = bench.join(crew, "lead", "warrior63pre", 10, 0, { hp = hp, mp = 30 })
            mate.stock["동동주"], lead.stock["동동주"] = 500, 500
            local mobs = {
                { x = 11, y = 0, dealt = { mate = 2, lead = 1 } },
                { x = 10, y = 1, dealt = { lead = 2, mate = 1 } },
                { x = 9, y = 1, dealt = { mate = 2, lead = 1 } },
                { x = 8, y = 0, dealt = { mate = 1 } },
                { x = 11, y = 1, dealt = { lead = 1 } },
            }
            for id, mob in ipairs(mobs) do
                if (change or {}).gone ~= id then
                    bench.mob(crew, id, mob.x, mob.y, { damage = 125, period = 1000, acted = crew.now - 900, hp = 40000, max_hp = 40000, dealt = (change or {}).dealt ~= nil and id == 1 and change.dealt or mob.dealt })
                end
            end
            bench.ready(crew)
            return crew, lead, crew.fled ~= nil and crew.fled.why or nil
        end
        local crew, lead, why = scene(100, 20)
        bench.equal(tactics.boxed(crew, lead), true, "its mate has no way out either")
        bench.equal(tactics.menaces(crew, crew.mobs[1], lead), true, "a mob kept from its mate strikes the one in its way")
        bench.equal(tactics.menaces(crew, crew.mobs[3], lead), false, "a mob out of reach does not")
        bench.equal(why, "peril", "the next blows would fell it")
        bench.equal(select(3, scene(1857, 20)), nil, "it stays while it stands the next blows")
        bench.equal(select(3, scene(1857, 60)), nil, "whatever mana its mate holds")
        crew, lead, why = scene(100, 20, { gone = 4 })
        bench.equal(tactics.boxed(crew, lead), false, "its mate can step aside")
        bench.equal(why, nil, "so it does not flee")
        crew, lead = scene(100, 20, { dealt = { mate = 1 } })
        bench.equal(tactics.menaces(crew, crew.mobs[1], lead), false, "a mob it never struck leaves it alone")
    end },
    { "a boxed in member holds out only until the first mob beside it falls, and its healers spend the mana they hold", function()
        local function fled(least, spells, mana)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior63", 10, 10)
            local mend = bench.join(crew, "mend", "poet63", 10, 14, { mp = mana })
            for index = 1, 4 do
                local hp = index == 1 and least or 1000000
                bench.mob(crew, index, 10 + ({ 1, -1, 0, 0 })[index], 10 + ({ 0, 0, 1, -1 })[index], { damage = 300, hp = hp, max_hp = 1000000, acted = crew.now - 100 })
            end
            mend.spells            = spells or mend.spells
            crew.harm, crew.fought = 100, 1000
            crew.toiled, crew.toil = 100, 1000
            bench.ready(crew)
            return crew.fled ~= nil and crew.fled.why or nil, crew, lead, mend
        end
        bench.equal(fled(1000000, {}, 0), "peril", "none falls before it does")
        bench.equal(fled(10, {}, 0), nil, "the weakest falls first and opens a way out")
        local _, crew, _, mend = fled(1000000, nil, 0)
        local heal             = { hp = 1000, mp = 100 }
        local plan             = { drink = "동동주" }
        mend.stock["동동주"]      = 100
        local dry              = tactics.restores(crew, mend, plan, heal, math.huge, crew.beat * 10)
        mend.mp                = 500
        local half             = tactics.restores(crew, mend, plan, heal, math.huge, crew.beat * 10)
        mend.mp                = 5000
        bench.equal(dry < half and half < 1000, true, "mana in hand pays for some of the heals")
        bench.equal(tactics.restores(crew, mend, plan, heal, math.huge, crew.beat * 10), 1000, "enough mana pays for all of them")
        bench.equal(math.abs(tactics.restores(crew, mend, plan, heal, math.huge, math.huge) - dry) < 0.001, true, "in the long run only drinks and rest count")
    end },
    { "a heal far weaker than a crew mate's is left out of the orders of a member that pays for its mana", function()
        local crew, lead, mend, more = trio()
        lead.spells = { ["대지의기원"] = true, ["백호참"] = true }
        lead.max_mp = 3916
        mend.spells = { ["봉황의기원"] = true, ["공력증강"] = true }
        bench.ready(crew)
        bench.equal(crew.orders.lead.steady, nil, "fifty against thirty thousand")
        bench.equal(crew.orders.mend.steady ~= nil, true, "the healer keeps its own")
        crew, lead, mend, more = trio()
        lead.spells = { ["대지의기원"] = true, ["백호참"] = true }
        lead.max_mp = 3916
        mend.spells = { ["천공의기원"] = true, ["공력증강"] = true }
        more.spells = { ["천공의기원"] = true, ["공력증강"] = true }
        bench.ready(crew)
        bench.equal(crew.orders.lead.steady ~= nil, true, "close to the mate's heal: kept")
        crew, lead, mend, more = trio()
        mend.spells = { ["봉황의기원"] = true, ["공력증강"] = true }
        more.spells = { ["생명의기원"] = true, ["공력증강"] = true }
        bench.ready(crew)
        bench.equal(crew.orders.more.steady ~= nil, true, "a member that refills its mana keeps a weaker heal")
    end },
    { "a mob aims at the member that dealt it the most, as the server picks", function()
        local crew, lead, mend = trio()
        local mob              = bench.mob(crew, 1, 10, 6, { dealt = { lead = 100 } })
        bench.ready(crew)
        bench.equal(mob.aims, "lead", "the only attacker")
        mob.dealt = { lead = 100, mend = 135 }
        bench.ready(crew)
        bench.equal(mob.aims, "mend", "over the ranged switch of the other")
        mob.dealt = { lead = 100, mend = 120 }
        bench.ready(crew)
        bench.equal(mob.aims, nil, "inside the switch margin either may hold it")
        bench.equal(mob.odds.mend > mob.odds.lead, true, "the odds follow the damage")
        mend.x, mend.y = 10, 7
        bench.ready(crew)
        bench.equal(mob.aims, "mend", "beside the mob the melee switch is enough")
        mend.dead = true
        bench.ready(crew)
        bench.equal(mob.aims, "lead", "a fallen attacker is forgotten")
    end },
    { "a mob aims at an attacker it sees before one that dealt it more off its screen, and forgets one that fell", function()
        local crew, lead, mend = trio()
        local mob              = bench.mob(crew, 1, 10, 6, { dealt = { lead = 100, mend = 1000 } })
        mend.x, mend.y         = 10, 16
        bench.ready(crew)
        bench.equal(mob.aims, "lead", "the other stands off the mob's screen")
        lead.elsewhere, crew.members.more.elsewhere = 1, 1
        bench.ready(crew)
        bench.equal(mob.aims, "mend", "the only one left on the floor")
        mend.dead = true
        bench.ready(crew)
        bench.equal(mob.dealt.mend, nil, "its record goes with its death")
    end },
    { "a poison counts as damage of its caster each time it lands, not when it is cast", function()
        local crew, lead = trio()
        local mob        = bench.mob(crew, 1, 10, 6, { hp = 1000, max_hp = 1000 })
        bench.ready(crew)
        local now = crew.now
        tactics.poisoning(crew, lead, mob, "중독")
        tactics.steep(crew, lead)
        bench.equal((mob.dealt or {}).lead, nil, "the cast itself deals nothing")
        mob.marks = { ["중독"] = now + 30000 }
        crew.now  = now + 2500
        tactics.steep(crew, lead)
        local dose = tactics.dose(crew, mob, "중독")
        bench.equal(dose > 0, true, "a tick deals something")
        bench.equal(mob.dealt.lead, 3 * dose, "two ticks landed and the third may have")
        tactics.steep(crew, lead)
        bench.equal(mob.dealt.lead, 3 * dose, "a tick counts once")
        mob.marks = {}
        crew.now  = now + 40000
        tactics.steep(crew, lead)
        bench.equal(mob.dealt.lead, 30 * dose, "the ticks missed are counted when it ends")
        bench.equal(next(lead.doses), nil, "and the poison is done")
        tactics.poisoning(crew, lead, mob, "중독")
        crew.now = crew.now + 2 * crew.beat
        tactics.steep(crew, lead)
        bench.equal(mob.dealt.lead, 30 * dose, "a poison that never took deals nothing")
        bench.equal(next(lead.doses), nil, "and is forgotten")
    end },
    { "a poison may land its first tick the moment it takes", function()
        local crew, lead = trio()
        local mob        = bench.mob(crew, 1, 10, 6, { hp = 1000, max_hp = 1000, dealt = { mend = 1 } })
        bench.ready(crew)
        tactics.poisoning(crew, lead, mob, "중독")
        mob.marks = { ["중독"] = crew.now + 30000 }
        tactics.steep(crew, lead)
        bench.equal(mob.dealt.lead, tactics.dose(crew, mob, "중독"), "the first tick")
        bench.ready(crew)
        bench.equal(mob.aims, "lead", "the mob may have turned already")
    end },
    { "a mob casts at the member it held once more after another takes it over", function()
        local crew, lead, mend = trio()
        local mob              = bench.mob(crew, 1, 10, 6, { id = 1037, hp = 700000, max_hp = 700000, period = 900, acted = 0, dealt = { mend = 100 } })
        mob.acted              = crew.now - 100
        bench.ready(crew)
        local function turns(member, till)
            local count = 0
            for _, caster in ipairs(tactics.armed(crew, member)) do
                count = count + rain.turns(caster, crew.now, crew.now + till)
            end
            return count
        end
        bench.equal(turns(mend, 5000) > 1, true, "the one it holds")
        bench.equal(turns(lead, 5000), 0, "nobody else")
        mob.dealt = { mend = 100, lead = 100000 }
        crew.rev  = (crew.rev or 0) + 1
        bench.ready(crew)
        bench.equal(mob.aims, "lead", "it will chase the other")
        bench.equal(turns(mend, 5000), 1, "the next cast still goes to the one it held")
        bench.equal(turns(lead, 5000) > 1, true, "the casts after go to the other")
        mob.acted = crew.now
        crew.rev  = crew.rev + 1
        bench.ready(crew)
        bench.equal(turns(mend, 5000), 0, "it turned after its act")
    end },
    { "a mob that acts with nobody on its screen holds the first one it sees", function()
        local crew, lead, mend = trio()
        local mob              = bench.mob(crew, 1, 10, 6, { id = 1037, hp = 700000, max_hp = 700000, period = 900, dealt = { lead = 1, mend = 1000 } })
        mob.acted              = crew.now - 100
        lead.x, lead.y         = 10, 16
        mend.x, mend.y         = 10, 17
        bench.ready(crew)
        lead.x, lead.y = 10, 12
        bench.ready(crew)
        mend.x, mend.y = 10, 12
        lead.x, lead.y = 11, 12
        bench.ready(crew)
        bench.equal(mob.aims, "mend", "the other dealt more")
        bench.equal(#tactics.armed(crew, lead) > 0, true, "the next cast still goes to the first one seen")
    end },
    { "a mob that lost its target from sight and sees it again still holds it until it acts", function()
        local crew, lead, mend = trio()
        local mob              = bench.mob(crew, 1, 10, 6, { id = 1037, hp = 700000, max_hp = 700000, period = 900, dealt = { lead = 1, mend = 1000 } })
        mob.acted              = crew.now - 100
        mend.x, mend.y         = 10, 16
        bench.ready(crew)
        bench.equal(mob.aims, "lead", "the other stands off its screen")
        mend.x, mend.y = 10, 12
        bench.ready(crew)
        bench.equal(mob.aims, "mend", "the other is back")
        bench.equal(#tactics.armed(crew, lead) > 0, true, "the next cast still goes to the one it held")
    end },
    { "a mob nobody hit aims at nobody when it only retaliates, at an unknown member when it seeks", function()
        local crew, lead = trio()
        local calm       = bench.mob(crew, 1, 10, 6, { id = 4, hp = 67, max_hp = 67 })
        local keen       = bench.mob(crew, 2, 14, 10, { id = 12, hp = 1300, max_hp = 1300 })
        local hurt       = bench.mob(crew, 3, 6, 10, { id = 4, hp = 60, max_hp = 67 })
        bench.ready(crew)
        bench.equal(calm.aims, false, "a retaliating mob at full hp")
        bench.equal(keen.aims, nil, "a seeking mob picked somebody")
        bench.equal(keen.odds.lead > keen.odds.mend, true, "the nearer member is the likelier")
        bench.equal(hurt.aims, nil, "a hurt mob was hit by somebody")
        crew.members.mend.elsewhere, crew.members.more.elsewhere = 1, 1
        bench.ready(crew)
        bench.equal(keen.aims, nil, "still unknown with one member on the floor")
        bench.equal(keen.odds.lead, 1, "whose odds are the whole")
    end },
    { "a mob that aims elsewhere hits the member that would shut its last step to its target", function()
        local danger     = require("crew.danger")
        local crew, lead = trio()
        local mob        = bench.mob(crew, 1, 10, 7, { dealt = { mend = 100 } })
        bench.ready(crew)
        bench.equal(danger.at(danger.view(crew, "lead"), 10, 8) < math.huge, true, "the one step it has left")
        bench.equal(danger.at(danger.view(crew, "lead"), 9, 7), math.huge, "a tile beside it that is not on its way")
        bench.equal(danger.at(danger.view(crew, "lead"), 10, 7) < math.huge, true, "its own tile is")
        bench.mob(crew, 2, 10, 8, { dealt = { lead = 100 } })
        bench.ready(crew)
        bench.equal(danger.at(danger.view(crew, "lead"), 9, 7) < math.huge, true, "with another mob on that step it hits whoever is beside it")
    end },
    { "a tile that cuts the lead off from ground it could step to costs the member on it, open ground costs nothing", function()
        local walls = {}
        for x = 0, 20 do
            walls[#walls + 1] = { x, 9 }
            walls[#walls + 1] = { x, 11 }
        end
        local crew = bench.crew(21, 21, walls)
        bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 8, 10)
        bench.mob(crew, 1, 12, 10)
        bench.ready(crew)
        local rooms = crew.rooms.mend
        bench.equal((rooms[10 * 21 + 8] or 0) > 0, true, "two back in a corridor cuts off what lies behind")
        bench.equal((rooms[10 * 21 + 9] or 0) > (rooms[10 * 21 + 8] or 0), true, "nearer the lead cuts off more")
        local open = bench.crew(21, 21, {})
        bench.join(open, "lead", "warrior4", 10, 10)
        bench.join(open, "mend", "poet4", 8, 10)
        bench.mob(open, 1, 12, 10)
        bench.ready(open)
        bench.equal(next(open.rooms.mend), nil, "no tile cuts anything off in the open")
        local ring = bench.crew(21, 21, {})
        bench.join(ring, "lead", "warrior4", 10, 10)
        bench.join(ring, "mend", "poet4", 10, 9)
        bench.join(ring, "more", "poet4", 10, 11)
        bench.join(ring, "next", "poet4", 9, 10)
        bench.mob(ring, 1, 11, 10)
        bench.ready(ring)
        bench.equal((ring.rooms.mend[9 * 21 + 10] or 0) > 0, true, "the last free side of a ringed lead is cut off by the mate on it")
    end },
    { "on the way back to a corpse a mob that neither attacks first nor was struck is left alone and waited out", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local rat  = bench.mob(crew, 1, 12, 10, { id = 8, hp = 2000, max_hp = 2000, damage = 10 })
        bench.mob(crew, 2, 13, 10)
        bench.ready(crew)
        lead.corpse = { x = 16, y = 10 }
        tactics.prey(crew)
        bench.equal(crew.prey[1], nil, "the quiet one")
        bench.equal(crew.prey[2], true, "the one that comes")
        rat.x, rat.dealt = 11, { lead = 3 }
        tactics.prey(crew)
        bench.equal(crew.prey[1], true, "struck, so it fights back")
    end },
    { "a full stack sends a lone member home only when it is worth more than the walk back costs", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.ready(crew)
        lead.stuffed, lead.haul = "쥐고기", 300
        crew.toll, crew.trek    = 0.01, 60000
        bench.equal(tactics.hauls(crew, lead), false, "600 of hunting for a stack of 300")
        crew.trek = 20000
        bench.equal(tactics.hauls(crew, lead), true, "200 of hunting for a stack of 300")
        crew.trek = nil
        bench.equal(tactics.hauls(crew, lead), true, "with no walk known it leaves as before")
    end },
    { "a member with no way to refill its mana cannot fight a floor whose mobs beat it bare and takes the crew out", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "warrior4", 10, 10)
        local mage = bench.join(crew, "mage", "mage4", 11, 10)
        bench.ready(crew)
        crew.map                = 856
        mage.dry, mage.bare     = true, { 301 }
        crew.orders.mage.charge = nil
        bench.equal(tactics.helpless(crew, "mage"), true, "nothing to drink, even with mana left")
        mage.dry = false
        bench.equal(tactics.helpless(crew, "mage"), false, "a drink left still fights")
        mage.dry = true
        crew.map = 2399
        bench.equal(tactics.helpless(crew, "mage"), false, "a floor it beats bare is hunted by swings")
        crew.map, mage.bare = 856, nil
        bench.equal(tactics.helpless(crew, "mage"), false, "nothing posted, nothing judged")
        mage.bare = { 301 }
        crew.orders.mage.charge = { mp = 50 }
        mage.mp = 50
        bench.equal(tactics.helpless(crew, "mage"), false, "a charge it can cast refills it")
        mage.mp = 49
        bench.equal(tactics.helpless(crew, "mage"), true, "a charge it cannot cast does not")
    end },
    { "a member that cannot fight the next floor bare turns back before the door, not behind it", function()
        local crew = bench.crew()
        local mage = bench.join(crew, "mage", "mage4", 11, 10)
        bench.ready(crew)
        crew.orders.mage.charge = nil
        mage.dry, mage.bare     = true, { 301 }
        mage.scrolls            = { ["노란비서"] = 1 }
        crew.map, crew.onward   = 0, { map = 856, target = 856 }
        crew.gate               = true
        bench.equal(tactics.helpless(crew, "mage"), true, "at the gate of a floor it cannot fight")
        tactics.service(crew)
        bench.equal(crew.leaving, "supply", "goes to refill")
        tactics.march(crew)
        bench.equal(crew.advance, false, "does not walk in")
        crew.onward = { map = 2399, target = 2399 }
        bench.equal(tactics.helpless(crew, "mage"), false, "a floor it beats bare is entered")
        crew.onward = { map = 856, target = 856 }
        mage.dry    = false
        bench.equal(tactics.helpless(crew, "mage"), false, "a drink left walks in")
        mage.dry    = true
        crew.graves = { [856] = true }
        bench.equal(tactics.helpless(crew, "mage"), false, "a corpse in there is still fetched")
        crew.graves, crew.gate = nil, nil
        crew.scouted           = {}
        local swept            = tactics.swept
        tactics.swept          = function()
            return false
        end
        local early            = tactics.helpless(crew, "mage")
        tactics.swept          = function()
            return true
        end
        local late             = tactics.helpless(crew, "mage")
        tactics.swept          = swept
        bench.equal(early, false, "the floor it can fight is hunted to the end")
        bench.equal(late, true, "then it turns back instead of moving on")
    end },
    { "a member that cannot fight bare does not walk between two floors of the same mobs, and a last floor is judged alone", function()
        local crew  = bench.crew()
        local lead  = bench.join(crew, "lead", "warrior4", 10, 10)
        local swept = tactics.swept
        bench.ready(crew)
        lead.scrolls            = { ["노란비서"] = 1 }
        lead.dry, lead.bare     = true, { 1143 }
        crew.orders.lead.charge = nil
        tactics.swept           = function()
            return true
        end
        local function leaving(map, onward, gate)
            crew.map, crew.gate, crew.parted = map, gate, nil
            crew.onward                      = onward ~= nil and { map = onward, target = onward } or nil
            tactics.service(crew)
            return crew.leaving
        end
        local before = leaving(1583, 1584)
        local inside = leaving(1584, 1585)
        local gate   = leaving(0, 1584, true)
        local ending = leaving(1593, nil)
        local safe   = leaving(2399, nil)
        tactics.swept = swept
        bench.equal(before, "supply", "in front of the floor")
        bench.equal(inside, "supply", "on the floor")
        bench.equal(gate, "supply", "at a gate without mobs")
        bench.equal(ending, "supply", "on a last floor it cannot fight")
        bench.equal(safe, nil, "on a last floor it beats bare")
    end },
    { "a floor counts as swept again only once every post is seen after the last mob whose place is lost", function()
        local crew   = bench.crew(21, 21)
        crew.entered = 100
        crew.scouted = {}
        for index in ipairs(require("crew.field").posts(crew.field)) do
            crew.scouted[index] = 500
        end
        bench.equal(tactics.swept(crew), true, "every post seen since entering")
        crew.lost[7] = 400
        bench.equal(tactics.swept(crew), true, "a mob lost before the posts were seen")
        crew.lost[8] = 600
        bench.equal(tactics.swept(crew), false, "a mob lost after them")
        crew.scouted[1] = 700
        bench.equal(tactics.swept(crew), false, "until every post is seen again")
        crew.lost[8] = nil
        bench.equal(tactics.swept(crew), true, "or the lost mob is found or felled")
    end },
    { "the lead passes over a mob outside its sight or farther per head than the floor's spacing, and keeps one it chases, one hurt and one that seeks in sight", function()
        local yield   = require("crew.yield")
        local spacing = yield.spacing
        local crew    = bench.crew(41, 41)
        bench.join(crew, "lead", "warrior4", 10, 10)
        local function calm(oid, x, y, change)
            local mob = bench.mob(crew, oid, x, y, change)
            mob.id    = mob.id or 14
            return mob
        end
        calm(1, 13, 10)
        calm(2, 10, 4)
        calm(3, 10, 16)
        calm(4, 11, 16)
        calm(5, 10, 20)
        calm(6, 16, 12, { hp = 1 })
        calm(7, 16, 14, { id = 17 })
        calm(8, 30, 30, { id = 17 })
        bench.ready(crew)
        bench.equal(crew.stranded, nil, "no rated floor: nothing passed over")
        yield.teams[crew.lead] = {}
        yield.spacing          = function()
            return 3
        end
        crew.map               = 392
        tactics.command(crew)
        yield.spacing, yield.teams[crew.lead] = spacing, nil
        local left                            = crew.stranded or {}
        bench.equal(left[1], nil, "two steps away alone: within the spacing")
        bench.equal(left[2], true, "five steps away alone: passed over")
        bench.equal(left[3], nil, "five steps away with a neighbour: kept")
        bench.equal(left[5], true, "outside the lead's sight: passed over")
        bench.equal(left[6], nil, "already hurt: kept")
        bench.equal(left[7], nil, "seeks and in sight: kept")
        bench.equal(left[8], true, "seeks but out of every sight: passed over")
        crew.members.lead.chase = { oid = 2 }
        yield.teams[crew.lead]  = {}
        yield.spacing           = function()
            return 3
        end
        tactics.command(crew)
        yield.spacing, yield.teams[crew.lead] = spacing, nil
        bench.equal((crew.stranded or {})[2], nil, "the mob the lead already chases stays")
    end },
    { "a striker's firepower leaves out a strike it has no mana for, or could not live through at full health", function()
        local function might(change, damage)
            local crew = bench.crew(40, 40)
            local lead = bench.join(crew, "lead", "warrior4", 20, 20, { swing = 1000 })
            bench.join(crew, "mend", "poet4", 20, 23)
            bench.mob(crew, 1, 20, 19, { damage = damage })
            bench.ready(crew)
            for key, value in pairs(change) do
                lead[key] = value
            end
            local order           = crew.orders.lead
            order.drink           = nil
            crew.orders.mend.pour = nil
            local power, _, able  = tactics.might(crew, lead, order)
            return able, power == crew.bents.lead.power
        end
        local able, whole = might({}, 1000)
        bench.equal(able and whole, true, "mana and health to spare: counted")
        able, whole = might({ mp = 0 }, 1000)
        bench.equal(able or whole, false, "no mana and nobody to give it: left out")
        able, whole = might({}, 5000000)
        bench.equal(able or whole, false, "one blow after it kills: left out")
    end },
    { "mobs on their way pay for a blast only when they make a count worth firing and add more than the wait takes", function()
        bench.equal(tactics.pays({}, 5, 0, 10, 1000, 0), false, "none on the way")
        bench.equal(tactics.pays({ 100, 100 }, 5, 0, 10, 1000, 0), false, "seven of the ten it takes")
        bench.equal(tactics.pays({ 100, 100 }, 8, 0, 10, 1000, 1), true, "ten for a tenth of a second")
        bench.equal(tactics.pays({ 100, 9000 }, 9, 9, 10, 1000, 1), true, "the first makes ten")
        bench.equal(tactics.pays({ 3000 }, 10, 10, 10, 1000, 1), false, "one more costs three times what it adds")
        bench.equal(tactics.pays({ 500 }, 10, 10, 10, 1000, 1), true, "one more costs half of what it adds")
    end },
    { "a mob is brought to the caster by a mate that it sees, not by the caster, a dead mate or one out of its sight", function()
        local crew = bench.crew(41, 21)
        local lead = bench.join(crew, "lead", "warrior4", 20, 10)
        local mend = bench.join(crew, "mend", "poet4", 30, 10)
        bench.mob(crew, 1, 21, 10, { hp = 1999999 })
        bench.mob(crew, 2, 32, 10, { hp = 1999999 })
        bench.equal(tactics.towed(crew, crew.mobs[2], lead), true, "beside the healer")
        bench.equal(tactics.towed(crew, crew.mobs[2], mend), false, "the caster itself brings nothing")
        mend.x = 1
        bench.equal(tactics.towed(crew, crew.mobs[2], lead), false, "out of its sight")
        mend.x, mend.dead = 30, true
        bench.equal(tactics.towed(crew, crew.mobs[2], lead), false, "dead")
    end },
    { "a floor is not expected to hold more unseen mobs than its population leaves", function()
        local crew = bench.crew(40, 40)
        crew.map   = 1494
        bench.join(crew, "me", "mage4", 10, 10)
        local whole = tactics.standing(crew, crew.map).count
        for id = 1, whole - 2 do
            bench.mob(crew, id, 3 + id % 12, 6 + id // 12)
        end
        bench.equal(tactics.survey(crew).unseen <= 2, true, "all but two met")
        crew.razed = { [crew.map] = { [1] = { id = 1143, at = crew.now - 1000000000 }, [2] = { id = 1143, at = crew.now - 1000000000 } } }
        bench.equal(tactics.survey(crew).unseen > 2, true, "two of them fell and came back unseen")
    end },
    { "a mob after a mate strikes the member beside it as likely as another mob takes the last tile on its way first", function()
        local crew = bench.crew()
        local me   = bench.join(crew, "me", "mage4", 11, 13)
        bench.join(crew, "mate", "mage4", 10, 15)
        bench.mob(crew, 1, 10, 13, { dealt = { mate = 1000 }, period = 700, acted = crew.now - 500, damage = 1000 })
        bench.ready(crew)
        bench.equal(tactics.blocked(crew, crew.mobs[1], me), 0, "its way is free")
        bench.equal(tactics.succumbs(crew, me, 0, 100, crew.now, true), 0, "nobody strikes")
        bench.mob(crew, 2, 11, 14, { dealt = { mate = 1000 }, period = 700, acted = crew.now - 700, damage = 1000 })
        bench.ready(crew)
        local sooner = tactics.blocked(crew, crew.mobs[1], me)
        assert(sooner > 0 and sooner < 1, "the other may take that tile first")
        assert(tactics.succumbs(crew, me, 0, 100, crew.now, true) > 0, "so the member may be struck")
        crew.mobs[2].acted = crew.now
        bench.equal(tactics.blocked(crew, crew.mobs[1], me), 0, "the other acts later")
        crew.mobs[2].x, crew.mobs[2].y = 10, 14
        bench.ready(crew)
        bench.equal(tactics.blocked(crew, crew.mobs[1], me), 1, "the tile is taken already")
    end },
    { "a mob that walked up and then stands still is expected to stand as long again before its next step", function()
        local crew = bench.crew(21, 21)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.mob(crew, 1, 10, 0, { period = 1000 })
        bench.ready(crew)
        local mob, kept = crew.mobs[1], {}
        tactics.closing(crew, kept, mob, lead)
        for step = 1, 7 do
            crew.now, mob.y = crew.now + 1000, step
            bench.equal(tactics.closing(crew, kept, mob, lead).pace, 1000, "keeps its pace while it walks")
        end
        crew.now = crew.now + 5000
        bench.equal(tactics.closing(crew, kept, mob, lead).pace, 5000, "stood for five seconds")
        crew.now, mob.y = crew.now + 1000, 8
        bench.equal(tactics.closing(crew, kept, mob, lead).pace < 2000, true, "walks again")
    end },
}
