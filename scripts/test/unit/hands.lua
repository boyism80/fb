local bench    = require("test.bench")
local combat   = require("crew.data.combat")
local field    = require("crew.field")
local magic    = require("crew.data.spells")
local hands    = require("crew.hands")
local legs     = require("crew.legs")
local tactics  = require("crew.tactics")
local supplies = require("crew.data.items")

local function conjured(crew, me, order, spare)
    local act = hands.conjure(crew, me, order, spare, 0)
    return act ~= nil and act() or nil
end

local function trio(change)
    local crew = bench.crew()
    local lead = bench.join(crew, "lead", "warrior4", 10, 10, change)
    local mend = bench.join(crew, "mend", "poet4", 10, 13)
    local more = bench.join(crew, "more", "poet4", 12, 13)
    return crew, lead, mend, more
end

local function warded(crew, member)
    member.buffs["보호"] = crew.now + 100000
    member.buffs["무장"] = crew.now + 100000
end

local function lean(map)
    local yield = require("crew.yield")
    yield.ground(map)
    yield.grounds[map] = {}
end

local function roaring(crew, ...)
    crew.map = 1330
    lean(crew.map)
    for _, member in ipairs({ ... }) do
        member.ready["극'백호참"], member.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
    end
end

local function scouted(crew)
    crew.scouted = crew.scouted or {}
    for index in ipairs(require("crew.field").posts(crew.field)) do
        crew.scouted[index] = crew.now + 1
    end
end

local function stocked(crew)
    local known = require("crew.tactics").survey(crew)
    known.total = math.ceil(known.density * known.count)
end

local function novice(crew, hp)
    local growth = require("crew.data.growth").MAGE[44]
    local me     = bench.join(crew, "me", "mage99", 10, 10, { hp = hp, max_hp = growth.hp, mp = growth.mp, max_mp = growth.mp, spells = {} })
    for _, entry in ipairs(require("crew.data.learning").MAGE) do
        if entry.level <= 44 and entry.names[1] ~= "비영사천문" and entry.names[1] ~= "성황령" and entry.names[1] ~= "무장" then
            me.spells[entry.names[1]] = true
        end
    end
    return me
end

return {
    { "a member with nothing left after a charge prices the tiles on its way, not only the one it stops at", function()
        local tactics = require("crew.tactics")
        local hands   = require("crew.hands")
        local hunting = require("crew.data.hunting")
        local id
        for each, one in pairs(hunting.mobs) do
            local skill = #(one.skills or {}) == 1 and one.hexes == nil and one.skills[1] or nil
            if skill ~= nil and skill.shape == "front" and skill.chance > 0 and (id == nil or each < id) then
                id = each
            end
        end
        local function price(walls, shift)
            local crew = bench.crew(21, 21, walls)
            bench.join(crew, "lead", "warrior4", 4, 6)
            local mend = bench.join(crew, "mend", "mage4", 10, 10, { hp = 100 })
            bench.mob(crew, 1, 9, 11, { id = id, aims = "lead", face = 1, acted = crew.now - 750 + (shift or 300) })
            bench.ready(crew)
            crew.mobs[1].aims, crew.mobs[1].face = "lead", 1
            local view = hands.jeopardy(crew, mend, crew.orders.mend)
            return function(x, y)
                return view(y * crew.field.width + x)
            end
        end
        local corridor = {}
        for x = 0, 20 do
            corridor[#corridor + 1] = { x, 9 }
        end
        local shut = price(corridor)
        bench.equal(shut(10, 10), 0, "where it stands")
        bench.equal(shut(9, 10) > 0, true, "in front of the mob")
        bench.equal(shut(8, 10) > 0, true, "past it")
        bench.equal(price()(10, 8), 0, "another way")
        bench.equal(price()(8, 9), 0, "around it")
        bench.equal(shut(8, 11) > 0, true, "never through the mob")
    end },
    { "a lone healer wards itself, since nobody else can", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 13)
        warded(crew, lead)
        bench.ready(crew)
        local seen = {}
        for _ = 1, 4 do
            local action = hands.act(crew, mend, crew.orders.mend)
            if action ~= nil and action.kind == "cast" and action.target == "mend" then
                seen[action.spell] = true
                mend.buffs[action.spell] = crew.now + 100000
            end
        end
        bench.equal(seen["무장"] and seen["보호"], true, "both wards on itself")
    end },
    { "on the way back to a corpse a mob beside that is no prey is swung at only when it comes at the crew: struck by it, or of a kind that attacks first", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local rat  = bench.mob(crew, 1, 11, 10, { id = 8, hp = 2000, max_hp = 2000, damage = 10 })
        bench.ready(crew)
        crew.prey  = {}
        local free = hands.act(crew, lead, crew.orders.lead)
        bench.equal(free ~= nil, true, "with no corpse to fetch it is fought as before")
        lead.swung, lead.lost   = nil, { map = 7, x = 3, y = 3 }
        lead.casting, rat.dealt = nil, nil
        lead.ready              = {}
        for spell in pairs(lead.spells or {}) do
            lead.ready[spell] = crew.now + 100000
        end
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action == nil or action.kind ~= "swing", true, "left alone")
        rat.dealt = { lead = 5 }
        action    = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.kind, "swing", "struck before, so it fights back")
        rat.dealt, rat.id = nil, nil
        action            = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.kind, "swing", "an unknown kind is taken to attack first")
    end },
    { "a striker with mobs on three sides and a wall on the fourth strikes the mob that keeps the wall at its back", function()
        local crew = bench.crew(21, 21, { { 10, 11 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 14)
        bench.mob(crew, 1, 11, 10, { hp = 100 })
        bench.mob(crew, 2, 9, 10, { hp = 100 })
        bench.mob(crew, 3, 10, 9)
        bench.ready(crew)
        lead.casting = crew.now + crew.beat
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.oid, 3, "the weaker mobs on the sides would leave one behind")
    end },
    { "a striker counts on every healer in sight, each for its heal cut by its charge cycle and duty, and by its hp above the charge line when cornered", function()
        local crew = bench.crew(21, 21, { { 10, 14 }, { 9, 13 } })
        local lead = bench.join(crew, "lead", "warrior63", 10, 10)
        local mend = bench.join(crew, "mend", "poet63", 10, 13)
        local more = bench.join(crew, "more", "poet63", 14, 13)
        bench.ready(crew)
        local plan = crew.orders.mend
        assert(plan.charge ~= nil and plan.guard == nil, "healers that charge unguarded")
        local heals = mend.max_mp / plan.steady.mp
        local full  = plan.steady.hp * require("crew.data.combat").duty * heals / (heals + 1 / require("crew.data.spells").spells[plan.charge.spell].chance)
        local flows = tactics.relief(crew, lead)
        bench.equal(#flows, 2, "both healers")
        bench.equal(math.floor(flows[1].hp + 0.5), math.floor(full + 0.5), "a free healer gives its cut heal")
        mend.mp, more.mp = plan.steady.mp, plan.steady.mp
        local charged    = tactics.relief(crew, lead)
        mend.mp, more.mp = plan.charge.mp - 1, plan.charge.mp - 1
        local drunk      = tactics.relief(crew, lead)
        bench.equal(math.floor(math.min(drunk[1].at, drunk[2].at) - math.min(charged[1].at, charged[2].at) + 0.5), math.floor(crew.beat + 0.5),
            "one that must drink before the charge, a beat later still")
        mend.mp, more.mp = mend.max_mp, more.max_mp
        bench.mob(crew, 1, 10, 12, { damage = 100 })
        bench.mob(crew, 2, 11, 13, { damage = 100 })
        bench.ready(crew)
        bench.equal(tactics.cornered(crew, mend), true, "walls and mobs on every side")
        local hold = tactics.hold(crew, mend, plan)
        assert(hold ~= nil and hold < mend.max_hp, "a charge line below full hp")
        mend.hp = mend.max_hp
        bench.equal(#tactics.relief(crew, lead), 2, "a cornered healer at full hp still gives all of it")
        mend.hp = math.floor((hold + mend.max_hp) / 2)
        flows = tactics.relief(crew, lead)
        local cut = nil
        for _, flow in ipairs(flows) do
            cut = (cut == nil or flow.hp < cut) and flow.hp or cut
        end
        bench.equal(math.floor(cut / full * 10 + 0.5), 5, "half way above the line: half of it")
        mend.hp = hold
        bench.equal(#tactics.relief(crew, lead), 1, "at the line: none of it")
    end },
    { "a cornered healer with no guard keeps its hp above the line its charge would leave it at, before anything else", function()
        local crew = bench.crew(21, 21, { { 10, 14 }, { 9, 13 } })
        local lead = bench.join(crew, "lead", "warrior63", 10, 10)
        local mend = bench.join(crew, "mend", "poet63", 10, 13)
        bench.mob(crew, 1, 10, 12, { damage = 100 })
        bench.mob(crew, 2, 11, 13, { damage = 100 })
        lead.hp = lead.max_hp // 2
        bench.ready(crew)
        local hold = tactics.hold(crew, mend, crew.orders.mend)
        mend.hp = hold - 1
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.target, "mend", "below the line: itself")
        mend.hp = math.min(hold + crew.orders.mend.steady.hp, mend.max_hp)
        action = hands.act(crew, mend, crew.orders.mend)
        assert(action == nil or action.target ~= "mend", "above the line: not itself")
    end },
    { "a healer with gear to put on wears it before a cast, unless a member is about to die or a mob is beside it", function()
        local crew = bench.crew(21, 21)
        local lead = bench.join(crew, "lead", "warrior63", 10, 10)
        local mend = bench.join(crew, "mend", "poet63", 10, 13)
        bench.mob(crew, 1, 11, 10, { damage = 100 })
        warded(crew, lead)
        warded(crew, mend)
        lead.hp = lead.max_hp - 600
        bench.ready(crew)
        local cast = hands.run(crew, mend, crew.orders.mend)
        bench.equal(cast ~= nil and cast.kind, "cast", "a cast is due")
        mend.wear = "투사의칼"
        local action = hands.run(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.kind, "wear", "worn first")
        lead.hp = 50
        tactics.review(crew)
        action = hands.run(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.kind, "cast", "a member about to die comes first")
        lead.hp = lead.max_hp - 600
        bench.mob(crew, 2, 10, 14, { damage = 100 })
        tactics.review(crew)
        action = hands.run(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.kind, "cast", "not with a mob beside it")
    end },
    { "a member with a mob beside it and nothing to do turns its back from it", function()
        local crew, lead, mend = trio()
        for _, member in pairs(crew.members) do
            warded(crew, member)
        end
        mend.facing = 1
        bench.mob(crew, 1, 10, 14)
        bench.ready(crew)
        local face = hands.facing(crew, mend)
        assert(face ~= nil and face ~= 1, "a mob behind it")
        mend.facing = face
        bench.equal(hands.facing(crew, mend), nil, "settled")
    end },
    { "the striker is who stands blows and hits beside the mob the most, not the sturdiest", function()
        local crew = bench.crew()
        bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 100 })
        bench.join(crew, "healer", "poet35", 10, 13, { max_hp = 5000, hp = 5000 })
        bench.ready(crew)
        bench.equal(crew.lead, "fighter", "lead")
        bench.equal(crew.orders.fighter.legs, "engage", "fighter legs")
        bench.equal(crew.orders.healer.legs, "follow", "healer legs")
        crew = bench.crew()
        bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 100 })
        bench.join(crew, "other", "warrior35", 10, 13, { swing = 100, max_hp = 3000, hp = 3000 })
        bench.ready(crew)
        bench.equal(crew.lead, "other", "the sturdier of two that hit alike")
    end },
    { "a mob on the striker's own tile does not keep it from the mob beside it", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 100 })
        warded(crew, lead)
        bench.mob(crew, 1, 10, 9, { hp = 5000, damage = 10 })
        bench.mob(crew, 2, 10, 10, { hp = 5000, damage = 10 })
        lead.casting = crew.now + 1000
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.fighter)
        bench.equal(action ~= nil and action.kind, "swing", "swings")
        bench.equal(action ~= nil and action.oid, 1, "at the mob beside it")
    end },
    { "with no mob beside it the striker keeps up the buffs that sharpen its swing, the strongest of the multiplied attacks only", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 100 })
        bench.join(crew, "healer", "poet35", 10, 13)
        bench.ready(crew)
        local cast = {}
        for _ = 1, 6 do
            local action = hands.act(crew, lead, crew.orders.fighter)
            if action == nil then
                break
            end
            cast[#cast + 1] = action.spell
            lead.buffs[action.spell] = crew.now + 600000
        end
        table.sort(cast)
        bench.equal(table.concat(cast, ","), "삼중공격,신의축복,측면공격,후면공격", "kept")
        bench.equal(crew.orders.healer.keeps, nil, "the healer keeps none")
        lead.buffs["삼중공격"] = crew.now
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        lead.casting = crew.now + crew.beat
        local action = hands.act(crew, lead, crew.orders.fighter)
        bench.equal(action ~= nil and action.kind, "swing", "a mob beside: swing")
        lead.casting = nil
        action       = hands.act(crew, lead, crew.orders.fighter)
        bench.equal(action ~= nil and action.spell ~= "삼중공격", true, "and no buff beside it")
    end },
    { "a striker with no strike spends its mana on the target attack beside its swings, and drinks for it while the swing cools; one with a dearer strike keeps the mana", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 100 })
        lead.stock = { ["동동주"] = 200 }
        bench.join(crew, "healer", "poet35", 10, 13)
        for _, name in ipairs({ "삼중공격", "신의축복", "측면공격", "후면공격" }) do
            lead.buffs[name] = crew.now + 600000
        end
        bench.mob(crew, 1, 11, 10, { hp = 1500, max_hp = 1500, damage = 70, period = 1000 })
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.fighter)
        bench.equal(action ~= nil and action.spell, "백열장", "the attack on the cast clock")
        bench.equal(action ~= nil and action.prey, 1, "on the mob it swings at")
        lead.casting = crew.now + crew.beat
        action       = hands.act(crew, lead, crew.orders.fighter)
        bench.equal(action ~= nil and action.kind, "swing", "and the swing on its own clock")
        lead.swung = crew.now + crew.swing
        bench.equal(hands.act(crew, lead, crew.orders.fighter), nil, "both cooling: nothing")
        lead.casting = nil
        lead.mp      = 0
        action       = hands.act(crew, lead, crew.orders.fighter)
        bench.equal(action ~= nil and action.kind, "drink", "out of mana: drink for it")
        crew = bench.crew()
        lead = bench.join(crew, "fighter", "warrior63", 10, 10, { swing = 100 })
        bench.join(crew, "healer", "poet63", 10, 13)
        bench.mob(crew, 1, 11, 10, { hp = 17000, max_hp = 17000, damage = 270, period = 1100 })
        bench.ready(crew)
        lead.swung = crew.now + crew.swing
        lead.ready["건곤대나이"] = crew.now + 10000
        bench.equal(#crew.orders.fighter.casts, 0, "the strike pays more per mana: no attack is kept")
        bench.equal(hands.act(crew, lead, crew.orders.fighter), nil, "so none is cast")
    end },
    { "a drain that lands only on mobs within its limit is no draw and hits only those mobs", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "fighter", "rogue99", 10, 10)
        bench.join(crew, "healer", "poet63", 10, 13)
        bench.mob(crew, 1, 11, 10, { hp = 1000, max_hp = 17000, damage = 270, period = 1100 })
        bench.mob(crew, 2, 12, 10, { hp = 2000, max_hp = 2000, damage = 270, period = 1100 })
        bench.ready(crew)
        local order = crew.orders.fighter
        bench.equal(order.draw ~= nil and order.draw.spell == "흡성대법", false, "not the draw")
        local drain = { spell = "흡성대법", shape = "one", mp = 60, damage = 3000, limit = 3000 }
        bench.equal(hands.hits(crew, lead, drain, crew.mobs[1]), 0, "the mob over the limit takes nothing")
        bench.equal(hands.hits(crew, lead, drain, crew.mobs[2]), 2000, "the mob within the limit takes its hp")
    end },
    { "a striker whose blows feed no strike trades them for the flanks while a healer covers it, and kites when it would die", function()
        local function pair(healer)
            local crew = bench.crew()
            local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 300 })
            if healer then
                bench.join(crew, "healer", "poet35", 10, 13)
            end
            for _, name in ipairs({ "측면공격", "후면공격" }) do
                lead.buffs[name] = crew.now + 600000
            end
            for oid, spot in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 9 }, { 13, 10 } }) do
                bench.mob(crew, oid, spot[1], spot[2], { hp = 1500, max_hp = 1500, damage = 70, period = 1000 })
            end
            bench.ready(crew)
            return crew, lead
        end
        local crew, lead = pair(true)
        bench.equal(crew.orders.fighter.brawl, true, "flanks worth the blows")
        lead.casting = crew.now + crew.beat
        local action = hands.act(crew, lead, crew.orders.fighter)
        bench.equal(action ~= nil and action.kind, "swing", "swing")
        bench.equal(action ~= nil and action.oid ~= 3, true, "the mob in front leaves another behind")
        crew = pair(false)
        bench.equal(crew.orders.fighter.brawl, nil, "no healer: no trading")
        crew, lead = pair(true)
        lead.hp = 100
        crew.members.healer.mp = 0
        bench.ready(crew)
        bench.equal(crew.orders.fighter.brawl, false, "about to die with no heal coming: kite")
    end },
    { "a striker alone trades blows for the flanks on its own heal, and kites when the heal cannot keep up or the mana is gone", function()
        local function alone(damage, mp)
            local crew = bench.crew()
            local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 300 })
            lead.spells["구름의기원"] = true
            lead.mp = mp or lead.mp
            for _, name in ipairs({ "측면공격", "후면공격" }) do
                lead.buffs[name] = crew.now + 600000
            end
            for oid, spot in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 9 }, { 13, 10 } }) do
                bench.mob(crew, oid, spot[1], spot[2], { hp = 1500, max_hp = 1500, damage = damage, period = 1000 })
            end
            bench.ready(crew)
            return crew
        end
        bench.equal(alone(70).orders.fighter.brawl, true, "its own heal covers the blows")
        bench.equal(alone(70, 0).orders.fighter.brawl, nil, "no mana for the heal: no trading")
        local crew = alone(2000)
        crew.members.fighter.hp = 100
        bench.ready(crew)
        bench.equal(crew.orders.fighter.brawl, false, "blows the heal cannot keep up with: kite")
    end },
    { "a striker whose hp is the fuel of its strikes keeps kiting even with the flanks on", function()
        local crew, lead = trio({ swing = 1000 })
        for _, name in ipairs({ "측면공격", "후면공격" }) do
            lead.buffs[name] = crew.now + 600000
        end
        for oid, spot in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 9 }, { 13, 10 } }) do
            bench.mob(crew, oid, spot[1], spot[2])
        end
        bench.ready(crew)
        bench.equal(crew.orders.lead.brawl, false, "brawl")
    end },
    { "a healer whose heals feed no strike spends the rest on a mob the striker does not hold, and on a held one only below the holder", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 300 })
        local mend = bench.join(crew, "healer", "poet35", 10, 14)
        bench.mob(crew, 1, 11, 10, { hp = 1500, max_hp = 1500, damage = 70, period = 1000 })
        bench.mob(crew, 2, 13, 14, { hp = 1500, max_hp = 1500, damage = 70, period = 1000 })
        warded(crew, lead)
        warded(crew, mend)
        bench.ready(crew)
        lead.hp                             = lead.max_hp - 600
        crew.mobs[1].dealt, crew.mobs[1].hp = { fighter = 1000 }, 1300
        local action                        = hands.run(crew, mend, crew.orders.healer)
        bench.equal(action ~= nil and action.spell, "화염주", "a hurt striker far from death is not healed")
        bench.equal(action ~= nil and action.prey, 2, "the loose mob first")
        crew.mobs[2] = nil
        bench.ready(crew)
        action = hands.run(crew, mend, crew.orders.healer)
        bench.equal(action ~= nil and action.prey, 1, "the held mob where the striker keeps it")
        crew.mobs[1].dealt, crew.mobs[1].hp = { fighter = 300 }, 1200
        action                              = hands.run(crew, mend, crew.orders.healer)
        bench.equal(action ~= nil and action.target, "fighter", "nothing it can hit without taking a mob from the striker: it fills the striker")
    end },
    { "a healer with nothing to do fills a striker that has no strike, and heals it in a fight when worst blows would kill it soon", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 300 })
        local mend = bench.join(crew, "healer", "poet35", 10, 14)
        warded(crew, lead)
        warded(crew, mend)
        bench.ready(crew)
        lead.hp = lead.max_hp // 2
        local action = hands.run(crew, mend, crew.orders.healer)
        bench.equal(action ~= nil and action.target, "fighter", "no mob in sight: the half-dead striker is filled")
        local mob = bench.mob(crew, 1, 11, 10, { hp = 1500, max_hp = 1500, damage = 70, period = 1000 })
        bench.mob(crew, 2, 13, 14, { hp = 1500, max_hp = 1500, damage = 70, period = 1000 })
        bench.ready(crew)
        local blow = crew.orders.fighter.blow
        lead.hp    = blow * (crew.pace * crew.horizon // mob.period - 1)
        bench.ready(crew)
        action = hands.run(crew, mend, crew.orders.healer)
        bench.equal(action ~= nil and action.target, "fighter", "the blows due within the horizon, critical ones counted by their odds, would kill it")
        lead.hp = math.min(lead.max_hp - 600, math.floor(blow * crew.pace * crew.horizon / mob.period * 3))
        bench.ready(crew)
        action = hands.run(crew, mend, crew.orders.healer)
        bench.equal(action ~= nil and action.spell, "화염주", "far from death even at worst it keeps attacking")
    end },
    { "a healer attacks only when what it deals beats the striker time and the blows the drawn mobs would cost", function()
        local function scene(striker, healer, spell)
            local crew = bench.crew()
            bench.join(crew, "lead", striker, 10, 10, { swing = 300 })
            local mend = bench.join(crew, "mend", healer, 10, 13)
            if spell ~= nil then
                mend.spells[spell] = true
            end
            warded(crew, crew.members.lead)
            warded(crew, mend)
            for oid, x in ipairs({ 11, 9 }) do
                bench.mob(crew, oid, x, 10, { hp = 3000, max_hp = 3000, damage = 100, cursed = true })
            end
            bench.ready(crew)
            return hands.run(crew, mend, crew.orders.mend)
        end
        local action = scene("warrior4", "poet4", "지진")
        bench.equal(action ~= nil and action.spell == "지진", false, "a poet beside the 백호참 fed by its heals: no 지진")
        action = scene("warrior35", "poet4", "지진")
        bench.equal(action ~= nil and action.spell, "지진", "a poet that fells what it would draw attacks")
        action = scene("warrior4", "mage4")
        bench.equal(action ~= nil and action.kind, "cast", "a mage attacks")
        bench.equal(action.target, nil, "with a spell of its own")
    end },
    { "a healer keeps its beat for the hp a striker is about to pay for its strike, up to what its heal gives", function()
        local function stake(ready, gap, period)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior4", 10, 10, { swing = 300 })
            local mend = bench.join(crew, "mend", "poet4", 10, 13)
            bench.mob(crew, 1, 10 + gap, 10, { hp = 3000000, max_hp = 3000000, damage = 100, period = period })
            bench.ready(crew)
            local strike             = crew.orders.lead.strike
            lead.ready[strike.spell] = crew.now + ready
            mend.stake               = nil
            return hands.stake(crew, mend, crew.orders.mend).delay, crew.orders.mend.steady.hp * strike.rate
        end
        local delay, most = stake(0, 1, 100000)
        bench.equal(delay, most, "the strike costs more than one heal gives")
        bench.equal(stake(60000, 1, 100000), 0, "no strike to come")
        bench.equal(stake(0, 2, 100000), 0, "no mob beside the striker")
    end },
    { "a charger at its hp floor spends the beat on its attack, and its drain spell at once beside a paralysed mob", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10)
        local mend = bench.join(crew, "mend", "mage99", 10, 13)
        warded(crew, lead)
        warded(crew, mend)
        local mob = bench.mob(crew, 1, 11, 13, { hp = 900000, max_hp = 900000, damage = 100, cursed = true })
        mob.marks = { ["마비"] = crew.now + 15000, ["중독"] = crew.now + 15000 }
        bench.ready(crew)
        local order      = crew.orders.mend
        mend.hp, mend.mp = order.charge.floor, mend.max_mp - 360
        bench.ready(crew)
        local action = hands.run(crew, mend, order)
        bench.equal(action ~= nil and action.spell, "헬파이어", "the drain spell is not held back for heals a charge refills")
        mend.ready["헬파이어"] = crew.now + 3000
        bench.ready(crew)
        action = hands.run(crew, mend, order)
        bench.equal(action ~= nil and action.spell ~= order.charge.spell, true, "a bar short of one cast is not charged")
        mend.mp = order.charge.mp
        bench.ready(crew)
        action = hands.run(crew, mend, order)
        bench.equal(action ~= nil and action.spell, order.charge.spell, "an empty bar is")
    end },
    { "a mob beside a healer does not stop its attack, and may be its prey", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 300 })
        local mend = bench.join(crew, "healer", "poet35", 10, 14)
        bench.mob(crew, 1, 10, 15, { hp = 1500, max_hp = 1500, damage = 70, period = 1000, dealt = { fighter = 1500 } })
        warded(crew, lead)
        warded(crew, mend)
        bench.ready(crew)
        local action = hands.run(crew, mend, crew.orders.healer)
        bench.equal(action ~= nil and action.spell, "화염주", "attacks")
        bench.equal(action ~= nil and action.prey, 1, "the mob beside it")
    end },
    { "a healer with a mob beside it steps away at once, a striker stays till the blow", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 300 })
        local mend = bench.join(crew, "healer", "poet35", 10, 13)
        bench.mob(crew, 1, 10, 14, { damage = 70, period = 1000, acted = crew.now, dealt = { fighter = 1 } })
        bench.mob(crew, 2, 10, 9, { damage = 70, period = 1000, acted = crew.now })
        warded(crew, lead)
        warded(crew, mend)
        bench.ready(crew)
        local step = legs.run(crew, mend, crew.orders.healer)
        assert(step ~= nil, "the healer stays beside a mob")
        local x, y = mend.x + field.DX[step], mend.y + field.DY[step]
        assert(math.abs(x - 10) + math.abs(y - 14) > 1, "the healer steps to a tile beside the mob")
        bench.equal(legs.run(crew, lead, crew.orders.fighter), nil, "the striker stays")
    end },
    { "a trading striker walks up to its prey through a blow the healer covers, a kiting one short of hp waits for a heavy blow of a mob that aims at it", function()
        local function scene(brawl, damage, hp)
            local crew = bench.crew()
            local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 300 })
            bench.join(crew, "healer", "poet35", 10, 13)
            bench.mob(crew, 1, 12, 10, { damage = damage, period = 1000, acted = crew.now - 800, dealt = { fighter = 1 } })
            warded(crew, lead)
            lead.spells = {}
            lead.hp     = math.floor(lead.max_hp * hp)
            bench.ready(crew)
            crew.orders.fighter.brawl = brawl
            lead.engaged              = crew.now
            return crew, lead
        end
        local crew, lead = scene(true, 70, 1)
        local step       = legs.run(crew, lead, crew.orders.fighter)
        assert(step ~= nil, "the trading striker stands off its prey")
        bench.equal(string.format("%d,%d", lead.x + field.DX[step], lead.y + field.DY[step]), "11,10", "steps beside the prey")
        crew, lead = scene(false, 700, 0.5)
        bench.equal(legs.run(crew, lead, crew.orders.fighter), nil, "the kiting striker waits")
    end },
    { "a healer short of the mana to attack while keeping the striker's heals charges it", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "fighter", "warrior35", 10, 10, { swing = 300 })
        local mend = bench.join(crew, "healer", "poet35", 10, 14)
        for oid, spot in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 9 }, { 13, 14 } }) do
            bench.mob(crew, oid, spot[1], spot[2], { hp = 1500, max_hp = 1500, damage = 70, period = 1000 })
        end
        warded(crew, lead)
        warded(crew, mend)
        bench.ready(crew)
        mend.mp = 200
        local action = hands.run(crew, mend, crew.orders.healer)
        bench.equal(action ~= nil and action.spell, "공력증강", "charge")
        mend.mp = mend.max_mp
        action = hands.run(crew, mend, crew.orders.healer)
        bench.equal(action ~= nil and action.spell, "화염주", "attack once filled")
    end },
    { "a healer whose heals feed the striker's strikes never attacks", function()
        local crew, lead, mend, more = trio()
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 15, 13)
        bench.ready(crew)
        local action = hands.run(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.prey or nil, nil, "no attack")
    end },
    { "a bent splits what a member puts out into melee, ranged and mend, and the most melee and sturdy leads", function()
        local crew = bench.crew()
        bench.join(crew, "knight", "knight", 10, 10)
        bench.join(crew, "bard", "bard", 10, 13)
        bench.join(crew, "mend", "poet4", 12, 13)
        bench.ready(crew)
        for _, name in ipairs({ "knight", "bard", "mend" }) do
            local bent = crew.bents[name]
            bench.equal(math.abs(bent.melee + bent.ranged + bent.mend - 1) < 1e-9, true, name .. " shares")
        end
        bench.equal(crew.lead, "knight", "lead")
        bench.equal(crew.bents.knight.free, 1, "the lead is free")
        bench.equal(crew.bents.mend.mend, 1, "a healer only mends")
        bench.equal(crew.bents.bard.free > 0 and crew.bents.bard.free < 1, true, "a frail striker is bound")
    end },
    { "a hurt member with no role of its own is still healed", function()
        local crew, lead, mend, more = trio()
        local idle                   = bench.join(crew, "idle", "poet4", 11, 12, { spells = {} })
        for _, member in ipairs({ lead, mend, more, idle }) do
            warded(crew, member)
        end
        idle.hp = idle.max_hp // 2
        bench.mob(crew, 1, 10, 5)
        bench.ready(crew)
        bench.equal(crew.orders.idle ~= nil, true, "a member with no role still has an order")
        local action = hands.run(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.target, "idle", "healed")
    end },
    { "a member whose attack beats what its heal adds to the strikes attacks, and heals the striker only in danger", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior63", 10, 10)
        local mend = bench.join(crew, "mend", "poet63", 10, 13)
        local mage = bench.join(crew, "mage", "mage99", 12, 13)
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, mage)
        bench.mob(crew, 1, 11, 10, { damage = 100 })
        lead.hp = lead.max_hp // 2
        bench.ready(crew)
        local order = crew.orders.mage
        local cast  = hands.act(crew, mage, order)
        assert(cast ~= nil and cast.kind == "cast" and cast.spell ~= order.steady.spell, "the mage attacks or curses while the striker is safe")
        lead.hp = 1
        bench.ready(crew)
        local stilled = hands.act(crew, mage, order)
        bench.equal(stilled.spell, order.stun.spell, "the mob beside a striker about to die is stilled first")
        crew.mobs[1].marks = { [order.stun.spell] = crew.now + 10000 }
        local saved        = hands.act(crew, mage, order)
        bench.equal(saved.spell .. ">" .. tostring(saved.target), order.steady.spell .. ">lead", "then the striker is healed")
    end },
    { "no mob beside the striker: nothing to do", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 10, 5)
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "action")
    end },
    { "a mob on a tile nobody walks onto, a door, is still struck", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        crew.field.open[10 * crew.field.width + 11] = false
        local action                                = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.oid, 1, "target")
        bench.equal(action ~= nil and action.face, 2, "facing")
    end },
    { "a mob beside a healthy striker: the strike, facing it", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action.kind, "cast", "kind")
        bench.equal(action.spell, "백호참", "spell")
        bench.equal(action.face, 2, "face")
    end },
    { "a striker too low to pay for the strike swings unless a step gets it out of reach at once", function()
        local crew, lead = trio({ hp = 20000 })
        local mob = bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action.kind == "cast" and action.spell or action.kind, "백호참", "a free side to step to")
        local x, y   = lead.x, lead.y
        lead.hp      = math.floor(lead.hp * (1 - crew.orders.lead.strike.cost))
        lead.casting = crew.now + crew.beat
        bench.ready(crew)
        local step = legs.run(crew, lead, crew.orders.lead)
        bench.equal(step ~= nil and math.abs(x + field.DX[step] - mob.x) + math.abs(y + field.DY[step] - mob.y) > 1, true, "the legs step away at once")
        lead.hp = 20000
        mob.acted = crew.now - mob.period
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead).kind, "swing", "its blow lands before the step")
        lead.casting = nil
        bench.equal(hands.act(crew, lead, crew.orders.lead).kind, "swing", "still too low with the cast clock free")
        lead.corpse = { x = 3, y = 3 }
        bench.equal(hands.act(crew, lead, crew.orders.lead).kind, "swing", "its corpse on the floor does not pay for a strike that deals less than the swings it would lose")
    end },
    { "a bare striker fetching its corpse strikes when that deals more before it falls than its swings would", function()
        local crew, lead                = trio()
        local mob                       = bench.mob(crew, 1, 11, 10)
        lead.corpse                     = { x = 3, y = 3 }
        lead.swing                      = 1
        lead.armor                      = 100
        lead.defense                    = 100
        mob.acted                       = crew.now
        bench.mob(crew, 2, 9, 10).acted = crew.now
        bench.ready(crew)
        local order = crew.orders.lead
        bench.equal(hands.act(crew, lead, order).kind, "cast", "at full hp")
        lead.hp = lead.max_hp // 50
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead).kind, "swing", "not once the strike deals less than the swings it would lose")
    end },
    { "a striker hits a mob beside it across a collision edge, as the server lets both sides hit", function()
        local crew, lead = trio({ hp = 20000 })
        crew.field.wall[lead.y * crew.field.width + lead.x] = 0xFF
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(field.joins(crew.field, lead.x, lead.y, field.toward(lead.x, lead.y, 11, 10)), nil, "no walk across")
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and (action.kind == "swing" or action.kind == "cast"), true, "kind")
        bench.equal(action ~= nil and action.oid, 1, "the mob across the edge")
    end },
    { "a healer out of mana drinks when the swing it has ready would only take the mob from its striker", function()
        local crew  = bench.crew(24, 24)
        local blade = bench.join(crew, "blade", "warrior4", 10, 10)
        local mend  = bench.join(crew, "mend", "poet4", 12, 10)
        bench.mob(crew, 1, 11, 10, { hp = 2000000, damage = 1000, aims = "blade", dealt = { blade = 1000000 } })
        mend.mp, mend.swing, mend.swung = 0, 1, 0
        mend.stock                      = { ["동동주"] = 200 }
        bench.ready(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.kind, "drink", "the swing is not made, so the drink is")
    end },
    { "a striker out of mana swings when its swing is ready and drinks for the attack only while the swing cools", function()
        local crew   = bench.crew()
        local spells = {}
        for _, name in ipairs({ "이중공격", "삼중공격", "사중공격", "신의축복", "측면공격", "후면공격", "백열장" }) do
            spells[name] = true
        end
        local lead = bench.join(crew, "lead", "warrior63", 10, 10, { swing = 100, mp = 0, spells = spells })
        lead.stock = { ["동동주"] = 200 }
        for name in pairs(spells) do
            lead.buffs[name] = crew.now + 600000
        end
        bench.mob(crew, 1, 11, 10, { hp = 17000, max_hp = 17000, damage = 270, period = 1100 })
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.kind, "swing", "the swing a drink would push back")
        lead.swung = crew.now + crew.swing
        action     = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.kind, "drink", "a drink while the swing cools")
        crew   = bench.crew()
        spells = {}
        for _, name in ipairs({ "이중공격", "삼중공격", "신의축복", "측면공격", "후면공격", "백열장", "대지의기원" }) do
            spells[name] = true
        end
        lead       = bench.join(crew, "lead", "warrior63", 10, 10, { swing = 100, mp = 0, spells = spells, hp = 1400, max_hp = 3228 })
        lead.stock = { ["동동주"] = 200 }
        for name in pairs(spells) do
            lead.buffs[name] = crew.now + 600000
        end
        bench.mob(crew, 1, 11, 10, { hp = 17000, max_hp = 17000, damage = 270, period = 1100 })
        bench.ready(crew)
        bench.equal(crew.orders.lead.steady ~= nil, true, "keeps mana for its heal")
        action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.kind, "swing", "a heal it keeps mana for waits for the swing too")
        lead.swung = crew.now + crew.swing
        action     = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.kind, "drink", "and drinks while the swing cools")
    end },
    { "a striker without mana drinks before the strike", function()
        local crew, lead = trio({ mp = 0, stock = { ["동동주"] = 5 } })
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action.kind, "drink", "kind")
    end },
    { "a striker whose healers are all dead swings and keeps its hp", function()
        local crew, lead, mend, more = trio()
        mend.dead, more.dead         = true, true
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(crew.orders.lead.bereft, true, "bereft")
        bench.equal(hands.act(crew, lead, crew.orders.lead).kind, "swing", "kind")
    end },
    { "a member that heals itself fights on when the only other healer falls", function()
        for _, profile in ipairs({ "mage4", "poet4" }) do
            local crew = bench.crew()
            local me   = bench.join(crew, "me", profile, 10, 10)
            local mate = bench.join(crew, "mate", profile, 12, 10)
            mate.dead  = true
            bench.mob(crew, 1, 11, 10)
            bench.ready(crew)
            bench.equal(crew.orders.me.bereft, false, profile .. " keeps its own heal")
        end
    end },
    { "a member that heals itself picks its strike on the next floor before its mate comes through", function()
        local crew     = bench.crew()
        local me       = bench.join(crew, "me", "mage4", 10, 10)
        local mate     = bench.join(crew, "mate", "mage4", 12, 10)
        mate.elsewhere = 245
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(crew.orders.me.bereft, false, "bereft")
        bench.equal(hands.conjure(crew, me, crew.orders.me, 0, 0) ~= nil, true, "strike")
    end },
    { "a striker that never had a healer still strikes", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(crew.orders.lead.bereft, false, "bereft")
        bench.equal(hands.act(crew, lead, crew.orders.lead).kind, "cast", "kind")
    end },
    { "of two mobs beside the striker the weaker is struck", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 11, 10)
        bench.mob(crew, 2, 9, 10, { hp = 500000 })
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead).oid, 2, "oid")
    end },
    { "a healer with a mob beside it casts its guard first", function()
        local crew, _, mend = trio()
        bench.mob(crew, 1, 10, 14)
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "금강불체", "spell")
    end },
    { "a guard is laid again only once the server has cleared the old one, and the beats until then go to other casts", function()
        local crew, lead, mend = trio()
        local clears           = require("crew.data.combat").expiry
        bench.mob(crew, 1, 10, 14)
        lead.hp = lead.max_hp // 2
        mend.buffs["금강불체"] = crew.now + 500
        bench.ready(crew)
        hands.act(crew, mend, crew.orders.mend)
        local ends               = mend.buffs["금강불체"]
        mend.buffs, mend.casting = {}, nil
        crew.now                 = ends + clears - 1
        bench.ready(crew)
        local early = hands.act(crew, mend, crew.orders.mend)
        bench.equal(early ~= nil and early.spell ~= "금강불체", true, "another cast while the old guard may still stand")
        mend.casting = nil
        crew.now     = ends + clears
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "금강불체", "the guard once it is cleared")
        mend.casting = nil
        mend.buffs["금강불체"] = crew.now + 12000
        bench.ready(crew)
        hands.act(crew, mend, crew.orders.mend)
        mend.buffs, mend.casting = {}, nil
        crew.now                 = crew.now + 1000
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "금강불체", "a guard gone long before its end is laid again at once")
    end },
    { "a safe healer heals a dying mate before its own guard, one about to die itself guards first", function()
        local crew, lead, mend = trio()
        bench.mob(crew, 1, 10, 14, { damage = 1 })
        bench.mob(crew, 2, 10, 9, { damage = 100000, period = 1000 })
        lead.hp = math.floor(lead.max_hp / 10)
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "백호의희원", "the big heal although some of it spills")
        crew.burst   = nil
        mend.casting = nil
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action.spell, crew.orders.mend.steady.spell, "the heal")
        bench.equal(action.target, "lead", "for the dying mate")
        crew = trio()
        lead, mend = crew.members.lead, crew.members.mend
        bench.mob(crew, 1, 10, 14, { damage = 100000, period = 1000 })
        bench.mob(crew, 2, 10, 9, { damage = 100000, period = 1000 })
        lead.hp = math.floor(lead.max_hp / 10)
        mend.hp = math.floor(mend.max_hp / 10)
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "금강불체", "its own guard")
    end },
    { "a paralysis for a dying mate is weighed against the heal by how long the mate lasts", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10, { hp = 300, mp = 0 })
        local mend = bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 2000, period = 1000 })
        bench.ready(crew)
        local action = hands.stun(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell, "마비", "a heal short of one blow adds no time, the paralysis does")
        crew = bench.crew()
        lead = bench.join(crew, "lead", "mage99", 10, 10, { hp = 300, mp = 0 })
        mend = bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 320, period = 1000 })
        bench.ready(crew)
        crew.orders.mend.stun.time = 1
        bench.equal(hands.stun(crew, mend, crew.orders.mend), nil, "a paralysis that ends at once adds less than the heal")
    end },
    { "a curse is cast only when it adds more harm over the mob's life than the best cast of this beat", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "mage99", 10, 10)
        local mend = bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 6, { damage = 10, hp = 10000000, max_hp = 10000000 })
        bench.ready(crew)
        warded(crew, crew.members.lead)
        warded(crew, crew.members.mend)
        local curse = crew.orders.mend.curse.spell
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, curse, "a mob with a long life is cursed first")
        crew = bench.crew()
        bench.join(crew, "lead", "mage99", 10, 10)
        mend = bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 6, { damage = 10, hp = 5000, max_hp = 5000 })
        bench.ready(crew)
        warded(crew, crew.members.lead)
        warded(crew, crew.members.mend)
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell ~= curse, true, "a mob two casts from death is attacked instead")
    end },
    { "a ward missing on the lead is laid before healing", function()
        local crew, lead, mend = trio({ hp = 700000 })
        bench.ready(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        assert(action.spell == "보호" or action.spell == "무장", "got " .. tostring(action.spell))
        bench.equal(action.target, "lead", "target")
        bench.equal(lead.booning[action.spell] > crew.now, true, "claim")
    end },
    { "a ward the server still held when it was renewed is laid again as soon as the server has let it go", function()
        local function again(left, after, wait)
            local crew, lead, mend = trio()
            bench.ready(crew)
            for _, member in pairs(crew.members) do
                warded(crew, member)
            end
            lead.buffs["보호"] = crew.now + left
            local function laid()
                local action = hands.act(crew, mend, crew.orders.mend)
                return action ~= nil and action.spell == "보호" and action.target == "lead"
            end
            bench.equal(laid(), false, "still on")
            crew.now           = crew.now + after
            lead.buffs["보호"] = nil
            bench.equal(laid(), true, "laid as it ends")
            crew.now = crew.now + wait
            return laid()
        end
        bench.equal(again(100, 100, 999), false, "the server may still hold it")
        bench.equal(again(100, 100, 1000), true, "let go")
        bench.equal(again(100, 1000, 100), false, "the last cast is still on its way")
        bench.equal(again(100, 1100, 1000), false, "a cast after the server let go is not doubted")
        bench.equal(again(100000, 100, 1000), false, "one lost to a fall is not doubted either")
    end },
    { "a lead boxed in without its ward gets the ward back between heals, unless the next heal must come first", function()
        local function laid(hp)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            local all  = { lead }
            for index, x in ipairs({ 8, 9, 11, 12 }) do
                all[#all + 1] = bench.join(crew, "mend" .. index, "poet4", x, 14)
            end
            bench.mob(crew, 1, 9, 10, { damage = 220010 })
            bench.mob(crew, 2, 11, 10, { damage = 144010 })
            bench.mob(crew, 3, 10, 9, { damage = 144010 })
            bench.mob(crew, 4, 10, 11, { damage = 134010 })
            for _, member in ipairs(all) do
                warded(crew, member)
            end
            lead.buffs["보호"] = nil
            lead.hp = math.floor(lead.max_hp * hp)
            bench.ready(crew)
            local wards, heals = 0, 0
            for index = 1, 4 do
                local name   = "mend" .. index
                local action = hands.act(crew, crew.members[name], crew.orders[name])
                if action ~= nil and action.spell == "보호" and action.target == "lead" then
                    wards = wards + 1
                elseif action ~= nil and action.target == "lead" then
                    heals = heals + 1
                end
            end
            return wards, heals, tactics.dying(crew, lead)
        end
        local wards, heals, dying = laid(0.9)
        bench.equal(dying, true, "the forecast has the lead falling")
        bench.equal(wards, 1, "one healer lays the ward")
        assert(heals >= 1, "the others keep healing")
        bench.equal((laid(0.05)), 0, "a lead one volley from death is healed first")
    end },
    { "two healers do not lay the same ward at once", function()
        local crew, _, mend, more = trio()
        bench.ready(crew)
        local first  = hands.act(crew, mend, crew.orders.mend)
        local second = hands.act(crew, more, crew.orders.more)
        assert(first.spell ~= second.spell or first.target ~= second.target, "same ward on the same member")
    end },
    { "a ward is laid by one healer even when the others have not heard of it", function()
        local crew, lead, mend, more = trio()
        bench.ready(crew)
        local boon = crew.orders.mend.boons[1]
        for _, ward in ipairs({ "lead", "mend", "more" }) do
            local keeper = hands.warden(crew, boon, ward)
            bench.equal(keeper ~= nil and keeper ~= ward, true, ward .. " has a keeper that is not itself")
            for _, healer in ipairs({ mend, more }) do
                lead.booning, mend.booning, more.booning = nil, nil, nil
                local action                             = hands.act(crew, healer, crew.orders[healer.name])
                local mine                               = action ~= nil and action.spell == boon.spell and action.target == ward
                bench.equal(mine == true and healer.name ~= keeper, false, healer.name .. " leaves " .. ward .. " to its keeper")
            end
        end
        mend.dead = true
        bench.equal(hands.warden(crew, boon, "lead"), "more", "the living healer takes over")
    end },
    { "a hurt lead is healed with the steady heal", function()
        local crew, lead, mend, more = trio({ hp = 700000 })
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        bench.ready(crew)
        crew.burst   = "more"
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action.spell, "봉황의기원", "spell")
        bench.equal(action.target, "lead", "target")
    end },
    { "the healer whose turn it is uses the big heal on the lead only", function()
        local crew, lead, mend, more = trio({ hp = 100000 })
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        mend.mp = 600000
        bench.ready(crew)
        crew.burst              = "mend"
        crew.orders.mend.charge = nil
        local action            = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action.spell, "백호의희원", "spell")
        bench.equal(action.target, "lead", "target")
    end },
    { "a member about to die is healed before the lead", function()
        local crew, lead, mend, more = trio({ hp = 700000 })
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        more.hp = 30000
        bench.mob(crew, 1, 12, 14)
        bench.mob(crew, 2, 13, 13)
        bench.ready(crew)
        crew.burst   = "more"
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action.target, "more", "target")
    end },
    { "a partner that can still stand two blows is not healed", function()
        local crew, lead, mend, more = trio({ hp = 100000 })
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        more.hp = more.max_hp * 47 // 100
        bench.mob(crew, 1, 11, 10)
        crew.mobs[1].cursed = true
        bench.ready(crew)
        crew.burst = "more"
        assert(more.hp > crew.orders.more.reserve, "partner under two blows")
        bench.equal(hands.act(crew, mend, crew.orders.mend).target, "lead", "target")
        bench.equal(hands.act(crew, more, crew.orders.more).target, "lead", "partner covers the lead")
    end },
    { "a partner is healed under two blows, and past them only while nobody else needs a heal", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        bench.mob(crew, 1, 11, 10)
        crew.mobs[1].cursed = true
        bench.ready(crew)
        more.hp = crew.orders.more.reserve
        bench.ready(crew)
        crew.burst = "more"
        bench.equal(hands.act(crew, mend, crew.orders.mend).target, "more", "target")
        more.hp = crew.orders.more.reserve + 1
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).target, "more", "healed with nothing else to do")
        lead.hp = lead.max_hp // 2
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).target, "lead", "the striker comes first again")
    end },
    { "a healer with mobs beside it that would fall first heals itself before the striker", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior63", 10, 10)
        local mend = bench.join(crew, "mend", "poet63", 10, 14)
        warded(crew, lead)
        warded(crew, mend)
        bench.mob(crew, 1, 9, 14, { damage = 300, period = 1100, cursed = true })
        bench.mob(crew, 2, 11, 14, { damage = 300, period = 1100, cursed = true })
        lead.hp = lead.max_hp // 2
        bench.ready(crew)
        mend.hp = 2 * crew.orders.mend.reserve
        bench.ready(crew)
        assert(mend.hp > crew.orders.mend.reserve, "the healer is above two blows")
        bench.equal(hands.act(crew, mend, crew.orders.mend).target, "mend", "the pressed healer")
        crew.mobs[1], crew.mobs[2] = nil, nil
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).target, "lead", "the striker once nothing presses the healer")
    end },
    { "a spell is soaked by the mob's defence like a blow, and a curse on the mob lets more of it through", function()
        local crew = trio()
        local mob  = bench.mob(crew, 1, 11, 10, { hp = 100000, max_hp = 100000, defense = -30 })
        bench.ready(crew)
        crew.curse   = 30
        local bare   = tactics.harm(crew, mob, 1000, "극진화열참주")
        mob.cursed   = true
        local cursed = tactics.harm(crew, mob, 1000, "극진화열참주")
        bench.equal(bare < 1000, true, "the defence takes its share of a spell")
        bench.equal(cursed > bare, true, "the curse gives it back")
    end },
    { "a mage curses a mob first unless one blow of the crew fells it anyway, or the curse saves no blow", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior63", 10, 10)
        local mage = bench.join(crew, "mage", "mage99", 12, 13)
        warded(crew, lead)
        warded(crew, mage)
        local mob = bench.mob(crew, 1, 11, 10, { hp = 3000, max_hp = 3000, damage = 100, defense = -30 })
        bench.ready(crew)
        local order = crew.orders.mage
        local curse = order.curse.spell
        local weak  = hands.act(crew, mage, order)
        bench.equal(weak ~= nil and weak.spell ~= curse, true, "a mob one blow fells is attacked, not cursed")
        mob.hp, mob.max_hp, mob.casts = 9000000, 9000000, nil
        bench.ready(crew)
        local stout = hands.act(crew, mage, order)
        bench.equal(stout ~= nil and stout.spell, curse, "a mob that takes many blows is cursed first")
    end },
    { "a mage curses a mob before the strike that only waits a beat for it", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        local mage = bench.join(crew, "mage", "mage4", 12, 13)
        warded(crew, lead)
        warded(crew, mage)
        local mob = bench.mob(crew, 1, 10, 6, { hp = 3000000, max_hp = 3000000, damage = 100, defense = -70 })
        mob.marks = { ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000, ["만파지독"] = crew.now + 30000 }
        lead.ready["삼매진화"], mage.ready["삼매진화"] = crew.now + 60000, crew.now + 60000
        bench.ready(crew)
        local order = crew.orders.mage
        local cast  = hands.act(crew, mage, order)
        bench.equal(cast ~= nil and cast.spell, order.curse.spell, "the curse goes out while the strikes are ready")
        mob.cursed = true
        bench.ready(crew)
        local after = hands.act(crew, mage, order)
        bench.equal(after ~= nil and after.kind == "cast" and after.spell ~= order.curse.spell, true, "then it strikes")
    end },
    { "a mage crew whose lead fights at the hp its charge leaves still curses while nothing is about to kill it", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10)
        local mage = bench.join(crew, "mage", "mage99", 12, 13)
        warded(crew, lead)
        warded(crew, mage)
        bench.mob(crew, 1, 17, 10, { hp = 9000000, max_hp = 9000000, damage = 100, defense = -70 })
        lead.hp = 100
        bench.ready(crew)
        local order = crew.orders.mage
        local cast  = hands.act(crew, mage, order)
        bench.equal(cast ~= nil and cast.spell, order.curse.spell, "the far mob is cursed though the lead is low")
    end },
    { "a healer with nothing to mend curses the mob nearest the striker before it is reached", function()
        local crew, lead, mend, more = trio()
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 13, 9)
        bench.mob(crew, 2, 10, 8)
        bench.ready(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action.spell, "혼마술", "spell")
        bench.equal(action.prey, 2, "nearest the striker")
        bench.equal(hands.act(crew, more, crew.orders.more).prey, 1, "the next one")
    end },
    { "a healer curses only the mobs the crew hunts, and none while the striker is on another map", function()
        local crew, lead, mend, more = trio()
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 13, 9)
        bench.mob(crew, 2, 10, 8)
        bench.ready(crew)
        crew.prey = { [1] = true }
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell == "혼마술", false, "no curse on the nearer mob the crew passes by")
        action = hands.act(crew, more, crew.orders.more)
        bench.equal(action ~= nil and action.prey, 1, "the hunted mob")
        crew.mobs[1].casts = nil
        crew.prey = {}
        action = hands.act(crew, more, crew.orders.more)
        bench.equal(action ~= nil and action.spell == "혼마술", false, "no curse on mobs the crew passes by")
        crew.prey = nil
        lead.elsewhere = 1
        for _, healer in ipairs({ mend, more }) do
            action = hands.act(crew, healer, crew.orders[healer.name])
            bench.equal(action ~= nil and action.spell == "혼마술", false, "no curse with the striker away")
        end
    end },
    { "two healers curse different mobs in the same beat", function()
        local crew, lead, mend, more = trio()
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        for oid = 1, 4 do
            bench.mob(crew, oid, 9 + oid, 7)
        end
        bench.ready(crew)
        local taken = {}
        for _ = 1, 2 do
            for _, healer in ipairs({ mend, more }) do
                local action = hands.act(crew, healer, crew.orders[healer.name])
                bench.equal(action.spell, "혼마술", "spell")
                bench.equal(taken[action.prey], nil, "cursed twice")
                taken[action.prey] = healer.name
            end
            for oid in pairs(taken) do
                crew.mobs[oid].cursed = true
            end
        end
        bench.equal(taken[2] == "mend" and taken[4] == "mend" and taken[1] == "more" and taken[3] == "more", true, "shares")
    end },
    { "a curse goes between the heals while the striker can spare one and waits when it cannot", function()
        local crew, lead, mend, more = trio({ hp = 700000 })
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 2, 10, 9)
        bench.mob(crew, 4, 10, 6)
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "혼마술", "hurt striker with hp to spare")
        lead.hp = crew.orders.lead.reserve
        bench.ready(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        assert(action.spell ~= "혼마술", "cursed with none to spare")
        bench.equal(action.target, "lead", "target")
    end },
    { "a healer boxed by mobs it cannot walk to heals itself before it curses, as every mob beside it strikes", function()
        local crew = bench.crew(21, 21, { { 13, 13 }, { 12, 14 }, { 12, 12 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10, { hp = 700000 })
        local mend = bench.join(crew, "mend", "poet4", 12, 13)
        bench.join(crew, "more", "poet4", 4, 4)
        for _, member in pairs(crew.members) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 13, 13, { period = 1000 })
        bench.mob(crew, 2, 12, 14, { period = 1000 })
        bench.mob(crew, 3, 10, 9)
        bench.ready(crew)
        local blow = crew.orders.mend.blow
        local hits = crew.pace * crew.horizon // 1000 - 1
        mend.hp    = math.floor(blow * hits * 2)
        bench.ready(crew)
        assert(crew.field.room[13 * crew.field.width + 12] < 2, "the mobs stand where no walk leads")
        assert(lead.slack == true, "the striker has room for a curse")
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell, crew.orders.mend.guard.spell, "its guard first")
        mend.ready[crew.orders.mend.guard.spell] = crew.now + 100000
        action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.target, "mend", "then it heals itself")
    end },
    { "the big heal goes out once the lead misses all of what it gives, and not before", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        mend.mp = mend.max_mp // 3
        bench.ready(crew)
        crew.burst              = "mend"
        crew.orders.mend.charge = nil
        lead.hp                 = lead.max_hp - mend.mp * 3 // 2
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "백호의희원", "none of it spills")
        lead.hp = lead.hp + 1
        local action = hands.act(crew, mend, crew.orders.mend)
        assert(action == nil or action.spell ~= "백호의희원", "it would spill over the bar")
    end },
    { "a ranged attacker without a charge drinks for its attack spell only when it has a mob to shoot", function()
        local crew = bench.crew(30, 30)
        local me = bench.join(crew, "me", "rogue35", 10, 10)
        me.spells = { ["백열장"] = true, ["대지의기원"] = true }
        me.stock["홍주"] = 10
        bench.ready(crew)
        local order = crew.orders.me
        me.mp       = order.draw.mp - 1
        bench.equal(order.steady ~= nil and order.steady.mp < order.draw.mp, true, "its heal costs less than its attack")
        bench.equal(hands.act(crew, me, order), nil, "no mob: keeps the drink")
        bench.mob(crew, 1, 14, 10)
        bench.ready(crew)
        local action = hands.act(crew, crew.members.me, crew.orders.me)
        bench.equal(action ~= nil and action.item, "홍주", "a mob in sight: drinks to shoot it")
        me.mp = crew.orders.me.draw.mp
        action = hands.act(crew, me, crew.orders.me)
        bench.equal(action ~= nil and action.spell, "백열장", "enough mana: shoots")
    end },
    { "a striker with a ranged attack draws each mob once and none it has struck", function()
        local crew, lead = trio()
        lead.spells["백열장"] = true
        tactics.assign(crew)
        bench.mob(crew, 1, 11, 10)
        bench.mob(crew, 2, 14, 10)
        bench.mob(crew, 3, 10, 15)
        bench.ready(crew)
        lead.ready[crew.orders.lead.strike.spell] = crew.now + 100000
        local first = hands.act(crew, lead, crew.orders.lead)
        bench.equal(first.spell, "백열장", "spell")
        bench.equal(first.prey, 2, "nearest far mob")
        local second = hands.act(crew, lead, crew.orders.lead)
        bench.equal(second.prey, 3, "next far mob")
        local third = hands.act(crew, lead, crew.orders.lead)
        bench.equal(third.oid, 1, "strikes the mob beside it")
        crew.mobs[1].x = 13
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "struck mob drawn again")
    end },
    { "a striker draws only a hunted mob", function()
        local crew, lead = trio()
        lead.spells["백열장"] = true
        tactics.assign(crew)
        bench.mob(crew, 1, 14, 10)
        bench.mob(crew, 2, 10, 15)
        bench.ready(crew)
        crew.prey = { [2] = true }
        bench.equal(hands.act(crew, lead, crew.orders.lead).prey, 2, "the hunted one")
        crew.prey = {}
        bench.ready(crew)
        crew.prey = {}
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action == nil or action.spell ~= "백열장", true, "none hunted: no draw")
    end },
    { "what each member dealt to a mob is kept, the most holds it, and the striker draws only a mob nobody holds", function()
        local crew, lead, mend = trio()
        local tactics = require("crew.tactics")
        lead.spells["백열장"] = true
        bench.mob(crew, 1, 15, 10)
        bench.mob(crew, 2, 10, 15)
        bench.ready(crew)
        bench.equal(tactics.aggro(crew, 1), nil, "nobody yet")
        tactics.deal(crew, 1, mend, 50000000)
        bench.equal(tactics.aggro(crew, 1), "mend", "the one that dealt")
        bench.equal(hands.act(crew, lead, crew.orders.lead).prey, 2, "the striker draws the other one")
        bench.equal(crew.mobs[2].dealt.lead > 0, true, "and what it dealt is kept")
        tactics.deal(crew, 1, lead, 60000000)
        bench.equal(tactics.aggro(crew, 1), "lead", "the most damage holds it")
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "nothing left to draw")
    end },
    { "a striker draws a mob a mate holds only when the draw makes it the one that dealt most, and none that already aims at it", function()
        local crew, lead, mend = trio()
        local tactics = require("crew.tactics")
        lead.spells["백열장"] = true
        bench.mob(crew, 1, 15, 10)
        bench.ready(crew)
        tactics.deal(crew, 1, mend, 1)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.prey, 1, "one draw takes it from the mate")
        crew.mobs[1].dealt = { mend = 50000000 }
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "the mate dealt more than a draw adds: no draw")
        crew.mobs[1].dealt = nil
        crew.mobs[1].aims  = "lead"
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "it already aims at the striker: no draw")
    end },
    { "a lone striker draws no mob that comes at it by itself, and still draws one that would stay or that a mate could take", function()
        local calm
        for id, kind in pairs(require("crew.data.hunting").mobs) do
            local attack = combat.attacks[kind.attack] or combat.attacks.NONE
            if attack.seeks ~= true and (calm == nil or id < calm) then
                calm = id
            end
        end
        local function drawn(mates, id)
            local crew = bench.crew(25, 25)
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            if mates then
                bench.join(crew, "mend", "poet4", 10, 13)
            end
            lead.spells["백열장"], lead.spells["초혼비무"], lead.spells["쇄혼비무"] = true, nil, nil
            tactics.assign(crew)
            bench.mob(crew, 1, 14, 10, { id = id })
            bench.ready(crew)
            local action = hands.act(crew, lead, crew.orders.lead)
            return action ~= nil and action.spell == "백열장"
        end
        bench.equal(drawn(false), false, "alone with a mob that comes")
        bench.equal(drawn(false, calm), true, "alone with a mob that stays")
        bench.equal(drawn(true), true, "with a mate that could take it")
    end },
    { "a striker does not draw a mob it sees across a wall when the walk round is longer than a screen", function()
        local walls = {}
        for y = 0, 39 do
            if y ~= 39 then
                walls[#walls + 1] = { 12, y }
            end
        end
        local function drawn(blocks)
            local crew = bench.crew(25, 40, blocks)
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            bench.join(crew, "mend", "poet4", 10, 13)
            lead.spells["백열장"] = true
            tactics.assign(crew)
            bench.mob(crew, 1, 14, 11)
            bench.ready(crew)
            local action = hands.act(crew, lead, crew.orders.lead)
            return action ~= nil and action.spell == "백열장"
        end
        bench.equal(drawn(walls), false, "no draw across the wall")
        bench.equal(drawn({}), true, "drawn once the way is open")
    end },
    { "healers lay the aura in turn: one at a time, the next only once the first is off and cooling", function()
        local crew, lead, mend, more = trio()
        lead.ready["포효검황"] = crew.now + 1000000
        mend.spells["파력무참"], more.spells["파력무참"] = true, true
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 11, 10)
        crew.mobs[1].cursed = true
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "파력무참", "first healer")
        assert((hands.act(crew, more, crew.orders.more) or {}).spell ~= "파력무참", "second healer cast with the first")
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        bench.ready(crew)
        assert((hands.act(crew, more, crew.orders.more) or {}).spell ~= "파력무참", "second aura over the first")
        mend.buffs["파력무참"] = nil
        bench.ready(crew)
        assert((hands.act(crew, mend, crew.orders.mend) or {}).spell ~= "파력무참", "cast while cooling")
        more.x, more.y = 12, 12
        bench.ready(crew)
        bench.equal(hands.act(crew, more, crew.orders.more).spell, "파력무참", "second healer once the first is off")
    end },
    { "the aura waits for a mob beside the striker, and is laid out of the striker's reach too", function()
        local crew, lead, mend, more = trio()
        lead.ready["포효검황"] = crew.now + 1000000
        mend.spells["파력무참"] = true
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 14, 10)
        crew.mobs[1].cursed = true
        bench.ready(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        assert(action == nil or action.spell ~= "파력무참", "cast with no mob beside the striker")
        crew.mobs[1].x = 11
        mend.y         = 14
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "파력무참", "out of reach with a mob beside the striker")
    end },
    { "one healer keeps its aura for the striker's blast while the blast is ready or back within the aura's cooldown, picked anew each review, the others lay theirs in turn", function()
        local crew, lead, mend, more = trio()
        mend.spells["파력무참"], more.spells["파력무참"] = true, true
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 11, 10)
        crew.mobs[1].cursed = true
        lead.ready["포효검황"] = crew.now + 60000
        bench.ready(crew)
        bench.equal(crew.keeper, "mend", "the first ready healer keeps its aura")
        local action = hands.act(crew, mend, crew.orders.mend)
        assert(action == nil or action.spell ~= "파력무참", "the keeper laid its aura")
        bench.equal(hands.act(crew, more, crew.orders.more).spell, "파력무참", "the other lays its aura")
        more.buffs["파력무참"], more.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        crew.now = crew.now + 45000
        more.buffs["파력무참"] = nil
        mend.ready["파력무참"] = crew.now + 30000
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.ready(crew)
        bench.equal(crew.keeper, nil, "no keeper with every aura cooling")
        crew.now = crew.now + 75000
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.ready["포효검황"] = crew.now + 1000000
        bench.ready(crew)
        bench.equal(crew.keeper, nil, "no keeper while the blast is beyond the aura's cooldown")
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "파력무참", "laid freely")
        lead.ready["포효검황"] = 0
        bench.ready(crew)
        bench.equal(crew.keeper, "mend", "a ready blast takes a keeper")
        crew.firing = true
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "파력무참", "the keeper lays it for the blast")
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        crew.firing = nil
        bench.ready(crew)
        bench.equal(crew.keeper, "more", "the other healer, off cooldown by now, keeps its aura next")
    end },
    { "a firing striker out of the laid aura gets one from a healer beside it, and none more once it is covered", function()
        local crew, lead, mend, more = trio()
        mend.spells["파력무참"], more.spells["파력무참"] = true, true
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 11, 10)
        crew.mobs[1].cursed = true
        mend.x, mend.y = lead.x, lead.y + 5
        more.x, more.y = lead.x, lead.y + 1
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        bench.ready(crew)
        crew.firing = false
        assert((hands.act(crew, more, crew.orders.more) or {}).spell ~= "파력무참", "a second aura in an ordinary fight")
        crew.firing = true
        bench.equal(hands.swelled(crew, lead), false, "the laid aura misses the striker")
        bench.equal(hands.act(crew, more, crew.orders.more).spell, "파력무참", "the healer beside the striker lays its own")
        more.buffs["파력무참"], more.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        bench.ready(crew)
        crew.firing = true
        bench.equal(hands.swelled(crew, lead), true, "covered with two auras up")
        mend.buffs["파력무참"], mend.ready["파력무참"] = nil, nil
        bench.ready(crew)
        crew.firing = true
        assert((hands.act(crew, mend, crew.orders.mend) or {}).spell ~= "파력무참", "another aura while the striker is covered")
    end },
    { "a floor's mobs already killed leave the blast's goal, and a floor all but cleared keeps the blast for the next one", function()
        local function scene(killed)
            local crew             = bench.crew(40, 40, nil, { { 0, 10, false, 1576 } })
            local lead             = bench.join(crew, "lead", "warrior4", 30, 10)
            local mend             = bench.join(crew, "mend", "poet4", 30, 13)
            local more             = bench.join(crew, "more", "poet4", 32, 13)
            crew.onward            = { map = 1576, target = 1576 }
            crew.route             = function(map)
                return map
            end
            crew.harm, crew.fought = 10000000, 10000
            roaring(crew, lead)
            crew.map = 1575
            for _, member in ipairs({ lead, mend, more }) do
                warded(crew, member)
            end
            for index = 1, killed do
                tactics.raze(crew, { oid = 1000 + index, id = index <= 16 and 1143 or 1144, at = crew.now })
            end
            bench.mob(crew, 1, 31, 10, { damage = 100, period = 100000 })
            stocked(crew)
            bench.ready(crew)
            return crew
        end
        local fresh = scene(0)
        bench.equal(tactics.standing(fresh, 1575).count, 31, "the whole table on a floor not hunted yet")
        bench.equal(fresh.blast ~= nil and fresh.blast.spell, "포효검황", "a full floor is planned for")
        local cleared = scene(27)
        bench.equal(tactics.standing(cleared, 1575).count, 4, "the killed are gone until they come back")
        bench.equal(cleared.blast, nil, "four left: kept for the next floor")
        cleared.map    = 1576
        cleared.onward = nil
        stocked(cleared)
        bench.ready(cleared)
        bench.equal(cleared.blast ~= nil and cleared.blast.spell, "포효검황", "planned again on the next floor")
        cleared.map = 1575
        cleared.now = cleared.now + 1700000
        bench.equal(tactics.standing(cleared, 1575).count, 31, "back once their time to return has passed")
    end },
    { "with no healer that knows the aura a striker's physical blast does not wait for one", function()
        local crew, lead = trio()
        roaring(crew, lead)
        for oid = 1, crew.catch + 3 do
            bench.mob(crew, oid, 11, 7 + oid)
        end
        bench.ready(crew)
        bench.equal(crew.aural, false, "nobody knows the aura")
        assert(crew.blast ~= nil, "no blast planned")
        bench.equal(crew.blast.physical, true, "the physical blast")
        crew.members.mend.spells["파력무참"] = true
        crew.assigned = nil
        crew.members.mend.dead = true
        bench.ready(crew)
        bench.equal(crew.blast, nil, "a physical blast waits while a healer that knows the aura is down")
    end },
    { "a striker raises its skill damage before it strikes", function()
        local crew, lead = trio()
        lead.spells["진백호령"] = true
        lead.ready["포효검황"] = crew.now + 1000000
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "진백호령", "buff first")
        lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "백호참", "then the strike")
        lead.buffs["진백호령"] = nil
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "백호참", "no buff while cooling")
    end },
    { "the blast waits while what it would deal keeps rising, and fires once it stops rising for a step of the mobs", function()
        local crew, lead, mend, more = trio()
        roaring(crew, lead)
        crew.ratios = { [crew.map] = 0.1 }
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        scouted(crew)
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.fire, false, "nothing in reach yet")
        for id = 1, 3 do
            bench.mob(crew, id, 12, 8 + id, { damage = 100, dealt = { lead = 1 } })
        end
        bench.ready(crew)
        bench.equal(crew.blast.fire, false, "mobs came into reach: waits")
        crew.now = crew.blast.grew + crew.blast.stride
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "fires once no more came for a step")
        lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
        lead.buffs["파력무참진"] = crew.now + 2000
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "포효검황", "cast where it stands")
        local noted = 0
        for _, mob in pairs(crew.mobs) do
            noted = noted + ((mob.dealt or {}).lead ~= nil and 1 or 0)
        end
        bench.equal(noted, 3, "every mob in reach is noted as struck by the caster")
    end },
    { "a blast about to be fired is taken back once nobody is left in its reach", function()
        local crew, lead, mend, more = trio()
        roaring(crew, lead)
        crew.ratios = { [crew.map] = 0.1 }
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        scouted(crew)
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.fire, false, "nothing in reach yet")
        for id = 1, 3 do
            bench.mob(crew, id, 12, 8 + id, { damage = 100, dealt = { lead = 1 } })
        end
        bench.ready(crew)
        bench.equal(crew.blast.fire, false, "mobs came into reach: waits")
        crew.now = crew.blast.grew + crew.blast.stride
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "fires once no more came for a step")
        lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
        lead.buffs["파력무참진"] = crew.now + 2000
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "포효검황", "cast where it stands")
        local noted = 0
        for _, mob in pairs(crew.mobs) do
            noted = noted + ((mob.dealt or {}).lead ~= nil and 1 or 0)
        end
        bench.equal(noted, 3, "every mob in reach is noted as struck by the caster")
        for oid in pairs(crew.mobs) do
            crew.mobs[oid] = nil
        end
        crew.now = crew.now + crew.beat
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.fire == true, false, "nothing to hit")
    end },
    { "with new mobs expected onward the blast is held and the striker walks on, and on a floor found sparse it fires where it stands", function()
        local function scene(map, ratio)
            local crew  = bench.crew(40, 21, nil, { { 0, 10, false, 7 } })
            local lead  = bench.join(crew, "lead", "warrior4", 30, 10)
            local mend  = bench.join(crew, "mend", "poet4", 30, 13)
            local more  = bench.join(crew, "more", "poet4", 32, 13)
            crew.onward = { map = 7 }
            roaring(crew, lead)
            crew.map    = map
            crew.ratios = { [map] = ratio }
            crew.route  = function(map)
                return map
            end
            for _, member in ipairs({ lead, mend, more }) do
                warded(crew, member)
            end
            lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
            bench.mob(crew, 1, 31, 10, { damage = 100, period = 2000 })
            bench.mob(crew, 2, 30, 9, { damage = 100, period = 2000 })
            bench.ready(crew)
            crew.mobs[1].dealt, crew.mobs[2].dealt = { lead = 1 }, { lead = 1 }
            bench.ready(crew)
            return crew, lead
        end
        local floor      = { map = 1330 }
        local crew, lead = scene(floor.map)
        bench.equal(crew.blast.fresh > 0, true, "the floor holds more mobs than the crew knows")
        bench.equal(crew.blast.fire, false, "held for the mobs expected on the way")
        bench.equal(require("crew.legs").run(crew, lead, crew.orders.lead), 4, "and the striker walks on toward the door")
        crew = scene(floor.map, 0)
        bench.equal(crew.blast.fire, false, "a floor found empty: waits a step of the mobs")
        crew.now = crew.blast.grew + crew.blast.stride
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "then fires where it stands")
    end },
    { "a healer a wall away is still counted on for its aura, by the steps it has to walk", function()
        local walls = {}
        for y = 6, 20 do
            walls[#walls + 1] = { 12, y }
        end
        local function soon(x, y)
            local crew = bench.crew(24, 21, walls)
            local lead = bench.join(crew, "lead", "warrior4", x, y)
            local mend = bench.join(crew, "mend", "poet4", 7, 14)
            mend.spells["파력무참"] = true
            bench.ready(crew)
            local name, after = tactics.aide(crew, lead)
            return name, after ~= nil and after / crew.pace or nil
        end
        bench.equal(select(2, soon(11, 14)), 1, "one step on its own side")
        local name, steps = soon(16, 10)
        bench.equal(name, "mend", "the one behind the wall is counted on")
        bench.equal(steps, 17, "after the walk around the wall")
    end },
    { "a boxed blast owner waits for mobs that see it and pay for the wait, and fires at once when none is left to come", function()
        local function scene(others, change, hp)
            local crew = bench.crew(40, 40, nil, { { 0, 20, false, 7 } })
            local lead = bench.join(crew, "lead", "warrior4", 20, 20)
            local mend = bench.join(crew, "mend", "poet4", 21, 21)
            roaring(crew, lead)
            lean(1578)
            lead.spells["동귀어진"] = true
            crew.map, crew.onward = 1578, { map = 7 }
            crew.route            = function(map)
                return map
            end
            warded(crew, lead)
            warded(crew, mend)
            crew.harm, crew.fought = 1000000000, 100000
            for id, tile in ipairs({ { 19, 20 }, { 21, 20 }, { 20, 19 }, { 20, 21 } }) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 }, hp = hp, max_hp = hp })
            end
            for id, tile in ipairs(others) do
                bench.mob(crew, 10 + id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
            end
            for key, value in pairs(change or {}) do
                crew[key] = value
            end
            bench.ready(crew)
            crew.now = crew.now + 1000
            bench.ready(crew)
            return crew, lead
        end
        local near = {}
        for y = 13, 24 do
            near[#near + 1] = { 11, y }
        end
        local crew = scene(near)
        bench.equal(crew.blast ~= nil and crew.blast.boxed ~= nil, true, "boxed")
        bench.equal(crew.blast.nigh, 12, "twelve see the striker from where they stand")
        bench.equal(crew.blast.fire, false, "waits for them")
        for _ = 1, 80 do
            crew.now = crew.now + 250
            bench.ready(crew)
        end
        bench.equal(crew.blast.nigh, 0, "they never came nearer")
        bench.equal(crew.blast.fire, true, "so it fires")
        local far = { { 1, 20 }, { 1, 22 }, { 1, 24 } }
        crew      = scene(far)
        bench.equal(crew.mobs[crew.blast.breach] ~= nil, true, "mobs it can kill in time: breaks through one of them")
        bench.equal(crew.blast.fire, false, "and keeps gathering")
        bench.equal(hands.act(crew, crew.members.lead, crew.orders.lead).oid, crew.blast.breach, "by hitting that mob")
        local seen = {}
        for x = 26, 34 do
            seen[#seen + 1] = { x, 20 }
        end
        crew = scene(seen, { harm = 0 }, 1000000000000)
        crew.known.count = crew.field.width * crew.field.height
        crew.now         = crew.now + 250
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.closed ~= nil, true, "still walled in once every mob of the floor is known")
        bench.equal(crew.blast.boxed, nil, "with nothing left to look for")
        bench.equal(crew.blast.bides, true, "waiting for the ones on their way is worth more than casting now")
        bench.equal(crew.blast.fire, false, "so the plan is neither dropped nor fired")
        crew = scene(far, nil, 1000000000000)
        bench.equal(crew.blast.breach, nil, "mobs it cannot kill in time are not broken through")
        bench.equal(crew.blast.nigh, 0, "too far to see the striker")
        bench.equal(scene({ { 30, 21 } }).blast.nigh, 1, "one that sees only the healer beside the striker comes as well")
        bench.equal(crew.blast.fire, true, "fires at once")
    end },
    { "an area caster that has decided to cast beside a wall first walks to an open tile near it", function()
        lean(1578)
        local legs = require("crew.legs")
        local crew = bench.crew(40, 40, nil, { { 39, 20, false, 7 } })
        local lead = bench.join(crew, "lead", "warrior4", 0, 20)
        roaring(crew, lead)
        warded(crew, bench.join(crew, "mend", "poet4", 0, 24))
        lead.spells["동귀어진"] = true
        crew.map, crew.onward = 1578, { map = 7 }
        crew.route            = function(map)
            return map
        end
        warded(crew, lead)
        crew.harm, crew.fought = 1000000000, 100000
        for id = 1, 16 do
            bench.mob(crew, id, 4 + (id - 1) % 4, 18 + (id - 1) // 4, { damage = 100, dealt = { lead = 1 } })
        end
        for _ = 1, 40 do
            bench.ready(crew)
            crew.known.count = crew.field.width * crew.field.height
            if crew.blast ~= nil and crew.blast.fire == true then
                break
            end
            crew.now = crew.now + 250
        end
        bench.equal(crew.blast ~= nil and crew.blast.fire, true, "beside the wall: it means to cast")
        bench.equal(crew.blast.hold, true, "but holds while an open tile is a step away")
        for _ = 1, 40 do
            if crew.blast.hold ~= true then
                break
            end
            local step = legs.run(crew, lead, crew.orders.lead)
            if step ~= nil then
                lead.x, lead.y = require("crew.field").walk(crew.field, lead.x, lead.y, step)
            end
            crew.now = crew.now + crew.pace
            bench.ready(crew)
        end
        bench.equal(crew.blast.fire == true and crew.blast.hold == false, true, "until it stands on one")
        bench.equal(tactics.room(crew.field, lead.x, lead.y), 1, "with no wall beside it")
        lead.x, lead.y, crew.blast.hold = 0, 20, true
        for id, tile in ipairs({ { 0, 19 }, { 1, 20 }, { 0, 21 } }) do
            crew.mobs[id].x, crew.mobs[id].y = tile[1], tile[2]
        end
        for _ = 1, 40 do
            crew.now = crew.now + crew.pace
            bench.ready(crew)
        end
        bench.equal(crew.blast.fire == true and crew.blast.hold == false, true, "shut in by mobs: it does not wait for a tile it cannot reach")
    end },
    { "a blast owner walled in by mobs and a mate knows it cannot walk on", function()
        local function closed(side, others)
            local crew = bench.crew(40, 40, nil, { { 0, 20, false, 7 } })
            local lead = bench.join(crew, "lead", "warrior4", 20, 20)
            bench.join(crew, "mend", "poet4", side[1], side[2])
            roaring(crew, lead)
            lean(1578)
            crew.map, crew.onward = 1578, { map = 7 }
            crew.route            = function(map)
                return map
            end
            warded(crew, lead)
            crew.harm, crew.fought = 1000000000, 100000
            for id, tile in ipairs({ { 19, 20 }, { 21, 20 }, { 20, 19 }, { 30, 21 }, table.unpack(others or {}) }) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
            end
            bench.ready(crew)
            return crew.blast.closed ~= nil
        end
        bench.equal(closed({ 20, 21 }, { { 19, 21 }, { 21, 21 }, { 20, 22 } }), true, "the mate on the last tile is walled in as well")
        bench.equal(closed({ 20, 21 }), false, "the mate on the last tile can step aside")
        bench.equal(closed({ 21, 21 }), false, "the last tile is free")
    end },
    { "a mob awaited for a blast is worth the wait only while it adds more than the blast loses held back that long", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 20, 20)
        warded(crew, lead)
        bench.ready(crew)
        local plan = nil
        for _, blast in ipairs(crew.orders.lead.blasts) do
            plan = blast.spell == "포효검황" and blast or plan
        end
        local held, value = {}, 0
        local body        = setmetatable({ x = 0, y = 0 }, { __index = lead })
        for id = 1, 18 do
            held[id] = bench.mob(crew, id, 21, 20)
            value    = value + math.min(tactics.amount(plan.damage, body, { x = 1, y = 0 }), held[id].hp)
        end
        bench.equal(value > 0, true, "the held mobs are worth a blast")
        local function worth(after)
            local late = { mob = bench.mob(crew, 19, 26, 20), steps = 6, after = after, since = crew.now, pace = 1000 }
            return tactics.waiting(crew, plan, lead, crew.orders.lead, 0, held, { late }, 0).worth
        end
        bench.equal(worth(1000) > value, true, "a second away: waited for")
        bench.equal(worth(150000) > value, false, "150 s away: not waited for, though the crew hunts on meanwhile")
    end },
    { "a mob that comes after its caster would have fallen is not waited for, even by a blast that health does not weaken", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "mage4", 20, 20)
        bench.ready(crew)
        local plan = nil
        for _, blast in ipairs(crew.orders.lead.blasts) do
            plan = blast.spell == "폭류유성" and blast or plan
        end
        local held = { bench.mob(crew, 1, 21, 20) }
        local late = { mob = bench.mob(crew, 2, 26, 20), steps = 6, after = 5000, since = crew.now, pace = 800 }
        local function counted(harm)
            local best = tactics.waiting(crew, plan, lead, crew.orders.lead, harm, held, { late }, 0, lead.mp)
            return best ~= nil and best.count or 0
        end
        bench.equal(counted(lead.max_hp / 20000), 1, "the caster outlasts the wait: the mob is counted")
        bench.equal(counted(lead.max_hp / 2500), 0, "the caster falls first: the mob is not counted")
    end },
    { "a blast owner that has been to the door gathers at the places it has not seen, and does not turn back to the door", function()
        local crew = bench.crew(40, 40, nil, { { 0, 20, false, 7 } })
        local lead = bench.join(crew, "lead", "warrior4", 1, 20)
        roaring(crew, lead)
        crew.map, crew.onward, crew.entered = 1578, { map = 7 }, 0
        crew.route                          = function(map)
            return map
        end
        crew.harm, crew.fought              = 1000000, 100000
        bench.join(crew, "mend", "poet4", 2, 22)
        bench.mob(crew, 1, 4, 22, { damage = 100, period = 1000, dealt = { lead = 1 } })
        stocked(crew)
        bench.ready(crew)
        local seen, turns, before = {}, 0, nil
        for _ = 1, 24 do
            local direction = require("crew.legs").run(crew, lead, crew.orders.lead)
            if direction ~= nil then
                local x, y = require("crew.field").walk(crew.field, lead.x, lead.y, direction)
                if x ~= nil then
                    if before ~= nil and before[1] == x and before[2] == y then
                        turns = turns + 1
                    end
                    before         = { lead.x, lead.y }
                    lead.x, lead.y = x, y
                end
            end
            seen[lead.y * 40 + lead.x] = true
            crew.now                   = crew.now + crew.pace
            crew.mobs[1].acted         = crew.now
            bench.ready(crew)
        end
        bench.equal(turns <= 1, true, "turned back " .. turns .. " times")
        bench.equal(lead.x > 6 or lead.y < 14 or lead.y > 26, true, "went on, ended at " .. lead.x .. "," .. lead.y)
    end },
    { "a boxed blast owner forgoes a blast that holds too few of the floor's mobs, until a larger crowd is in reach", function()
        local tactics = require("crew.tactics")
        local par     = tactics.par
        tactics.par   = function(crew)
            return crew.onward.target ~= nil and 5 or 0
        end
        local saves   = tactics.saves
        tactics.saves = function()
            return false
        end
        local function check()
            local function scene(target)
                local crew = bench.crew(40, 40, nil, { { 0, 20, false, 7 } })
                local lead = bench.join(crew, "lead", "warrior4", 20, 20)
                local mend = bench.join(crew, "mend", "poet4", 21, 21)
                roaring(crew, lead)
                crew.map, crew.onward = 1578, { map = 7, target = target }
                lean(crew.map)
                crew.route = function(map)
                    return map
                end
                warded(crew, lead)
                warded(crew, mend)
                crew.harm, crew.fought = 100000000, 100000
                crew.toiled, crew.toil = 1000000000, 1000000
                for id, tile in ipairs({ { 19, 20 }, { 21, 20 }, { 20, 19 }, { 20, 21 } }) do
                    bench.mob(crew, id, tile[1], tile[2], { damage = 100, hp = 700000, dealt = { lead = 1 } })
                end
                bench.ready(crew)
                bench.equal(crew.blast ~= nil, true, "planned on entry")
                crew.now = crew.now + 1000
                bench.ready(crew)
                return crew, lead
            end
            local crew, lead = scene(1579)
            bench.equal(crew.blast, nil, "four of the five it takes: kept")
            crew.now = crew.now + 5000
            bench.ready(crew)
            bench.equal(crew.blast, nil, "still standing there: not planned again")
            lead.x, crew.mobs[1] = 19, nil
            bench.ready(crew)
            bench.equal(crew.blast, nil, "one step off: the same crowd, not planned again")
            lead.x, lead.y = 20, 28
            bench.ready(crew)
            bench.equal(crew.blast, nil, "nor out of the reach it gave up in: no second gathering on this floor")
            for id, tile in ipairs({ { 19, 28 }, { 21, 28 }, { 20, 27 }, { 20, 29 }, { 19, 27 } }) do
                bench.mob(crew, 10 + id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
            end
            bench.ready(crew)
            bench.equal(crew.blast ~= nil, true, "five in reach: planned again")
            crew = scene(1579)
            bench.equal(crew.blast, nil, "boxed on arrival: given up")
            bench.mob(crew, 9, 31, 24, { damage = 100 })
            for id = 1, 4 do
                crew.mobs[id].id = crew.mobs[id].id or 1
                tactics.raze(crew, { oid = id, id = crew.mobs[id].id, at = crew.now })
                crew.mobs[id] = nil
                crew.now      = crew.now + 250
                bench.ready(crew)
                bench.equal(crew.blast ~= nil, id == 4, id == 4 and "that crowd felled: planned again" or "part of that crowd stands: still given up")
            end
            bench.equal(tactics.felled(crew, {}), false, "a plan given up with nothing gathered has no crowd to outlive")
            crew = scene(nil)
            bench.equal(crew.blast ~= nil and crew.blast.fire, true, "no next floor: fired")
        end
        local ok, fault = pcall(check)
        tactics.saves   = saves
        tactics.par     = par
        assert(ok, fault)
    end },
    { "a blast owner stops gathering once the crew's plain hunting would have dealt more than it has gathered", function()
        local function scene(rate, after)
            local crew = bench.crew(60, 60)
            local lead = bench.join(crew, "lead", "warrior4", 30, 30)
            local mend = bench.join(crew, "mend", "poet4", 31, 31)
            roaring(crew, lead)
            crew.map = 1578
            lean(crew.map)
            warded(crew, lead)
            warded(crew, mend)
            crew.harm, crew.fought = rate * 100000, 100000
            crew.toiled, crew.toil = rate * 100000, 100000
            for id, tile in ipairs({ { 29, 30 }, { 30, 29 }, { 32, 30 } }) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
            end
            bench.ready(crew)
            assert(crew.blast ~= nil, "no blast planned")
            crew.now = crew.now + after
            bench.ready(crew)
            return crew.blast ~= nil and crew.blast.seek == true
        end
        bench.equal(scene(500, 2000), true, "two seconds for three mobs: goes on")
        bench.equal(scene(800, 8000), true, "eight seconds for three mobs say little yet: goes on")
        bench.equal(scene(500, 20000), false, "twenty seconds: ten million of hunting lost for three mobs")
        bench.equal(scene(50, 20000), true, "a crew that hunts slowly gathers longer")
    end },
    { "a blast owner that gathered for long still waits for the mobs already on their way", function()
        local function scene(count)
            local crew = bench.crew(60, 60)
            local lead = bench.join(crew, "lead", "warrior4", 30, 30)
            local mend = bench.join(crew, "mend", "poet4", 31, 31)
            roaring(crew, lead)
            crew.map = 1578
            lean(crew.map)
            warded(crew, lead)
            warded(crew, mend)
            crew.harm, crew.fought = 500 * 100000, 100000
            crew.toiled, crew.toil = 500 * 100000, 100000
            for id, tile in ipairs({ { 29, 30 }, { 30, 29 }, { 32, 30 } }) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
            end
            bench.ready(crew)
            assert(crew.blast ~= nil, "no blast planned")
            crew.now = crew.now + 20000
            for id = 1, count do
                bench.mob(crew, 10 + id, 20, 24 + id, { damage = 100, dealt = { lead = 1 } })
            end
            bench.ready(crew)
            return crew.blast ~= nil and crew.blast.fire ~= true
        end
        bench.equal(scene(12), true, "twelve more two steps off: waits")
        bench.equal(scene(0), false, "none on the way: done")
    end },
    { "a blast owner goes on gathering while mobs follow it out of sight, and stops when they are dead", function()
        local function scene(follow)
            local crew = bench.crew(60, 60)
            local lead = bench.join(crew, "lead", "warrior4", 30, 30)
            local mend = bench.join(crew, "mend", "poet4", 31, 31)
            roaring(crew, lead)
            crew.map = 1578
            lean(crew.map)
            warded(crew, lead)
            warded(crew, mend)
            crew.harm, crew.fought = 500 * 100000, 100000
            crew.toiled, crew.toil = 500 * 100000, 100000
            for id, tile in ipairs({ { 29, 30 }, { 30, 29 }, { 32, 30 } }) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
            end
            for id = 4, 15 do
                bench.mob(crew, id, 20 + id, 34, { damage = 100, dealt = { lead = 1 } })
            end
            bench.ready(crew)
            assert(crew.blast ~= nil, "no blast planned")
            crew.now = crew.now + 20000
            for id = 4, 15 do
                crew.mobs[id], crew.lost[id] = nil, follow and crew.now or nil
            end
            bench.ready(crew)
            return crew.blast ~= nil and crew.blast.seek == true
        end
        bench.equal(scene(true), true, "twelve more on their way")
        bench.equal(scene(false), false, "three left and no more coming")
    end },
    { "a blast owner that holds nearly all its mobs stops walking once the walk has cost more than the rest would add, not for a moment's loss of reach", function()
        local function scene(after, scattered)
            local crew = bench.crew(60, 60)
            local lead = bench.join(crew, "lead", "warrior4", 30, 30)
            local mend = bench.join(crew, "mend", "poet4", 31, 31)
            roaring(crew, lead)
            crew.map = 1578
            lean(crew.map)
            warded(crew, lead)
            warded(crew, mend)
            crew.powers            = { lead = { total = 500 } }
            crew.toiled, crew.toil = 500 * 100000, 100000
            local held             = {}
            for id = 1, 24 do
                held[id] = bench.mob(crew, id, 27 + (id - 1) % 6, 26 + (id - 1) // 6, { damage = 100, dealt = { lead = 1 } })
            end
            bench.ready(crew)
            assert(crew.blast ~= nil, "no blast planned")
            local goal = crew.blast.goal
            crew.now   = crew.now + after
            if scattered then
                for id = 1, 6 do
                    crew.mobs[id].x = 45
                end
            end
            bench.ready(crew)
            return crew.blast ~= nil and crew.blast.seek == true, goal
        end
        local seeks, goal = scene(1000)
        bench.equal(goal > 24, true, "more are expected than it holds: " .. goal)
        bench.equal(seeks, true, "a second in: goes on for the rest")
        bench.equal(scene(1000, true), true, "six out of reach for a moment: goes on")
        bench.equal(scene(60000), false, "a minute more for the rest: stops")
    end },
    { "a blast owner with its goal held waits for its hp only while the hp comes in, and fires once the wait has cost more than full hp would add", function()
        local function scene(steps)
            local crew = bench.crew(60, 60)
            local lead = bench.join(crew, "lead", "warrior4", 30, 30)
            local mend = bench.join(crew, "mend", "poet4", 31, 31)
            roaring(crew, lead)
            crew.map = 1578
            lean(crew.map)
            warded(crew, lead)
            warded(crew, mend)
            crew.powers            = { lead = { total = 500 } }
            crew.toiled, crew.toil = 500 * 100000, 100000
            for id = 1, 60 do
                bench.mob(crew, id, 25 + (id - 1) % 10, 27 + (id - 1) // 10, { damage = 100, dealt = { lead = 1 } })
            end
            lead.hp = lead.max_hp // 2
            bench.ready(crew)
            assert(crew.blast ~= nil, "no blast planned")
            bench.equal(crew.blast.seek, false, "the goal is held")
            for _, step in ipairs(steps) do
                crew.now = crew.now + step[1]
                lead.hp  = lead.max_hp * step[2] // 100
                bench.ready(crew)
            end
            return crew.blast ~= nil and crew.blast.fire == true
        end
        bench.equal(scene({ { 2000, 60 }, { 2000, 70 } }), false, "ten in a hundred every two seconds: waits")
        bench.equal(scene({ { 30000, 50 }, { 30000, 50 }, { 30000, 50 } }), true, "none in ninety seconds: fires")
        bench.equal(scene({ { 2000, 80 }, { 1000, 75 } }), false, "a blow smaller than what was still to come: waits")
        bench.equal(scene({ { 2000, 80 }, { 1000, 55 } }), true, "the hp fell by more than what was still to come: fires before it is gone")
    end },
    { "the pace of plain hunting starts from the expected one and leans on the measured one as the fight goes on", function()
        local crew  = bench.crew()
        crew.map    = 1578
        crew.powers = { lead = { total = 700 } }
        bench.equal(tactics.plain(crew), 700, "nothing measured yet")
        crew.toiled, crew.toil = 0, 500
        local early = tactics.plain(crew)
        bench.equal(early > 350 and early < 700, true, "half a second with no hit says little: " .. early)
        crew.toiled, crew.toil = 400 * 60000, 60000
        local late = tactics.plain(crew)
        bench.equal(late > 400 and late < 440, true, "a minute at 400 says 400: " .. late)
    end },
    { "a member on another floor adds nothing to the pace of this one", function()
        local crew, _, mend = trio()
        crew.map            = 1578
        crew.powers         = { lead = { total = 700 }, mend = { total = 500 }, more = { total = 300 } }
        bench.equal(tactics.pace(crew), 1500, "all here: pace")
        bench.equal(tactics.plain(crew), 1500, "all here: plain")
        mend.elsewhere = crew.map + 1
        bench.equal(tactics.pace(crew), 1000, "one on another floor: pace")
        bench.equal(tactics.plain(crew), 1000, "one on another floor: plain")
        local mob    = { hp = 3000 }
        local _, one = hands.finish(crew, crew.members.more, mob, crew.members.lead, {})
        bench.equal(one, 3, "one on another floor: finish")
    end },
    { "a blast owner about to die gives up a blast under the par of its ground and fires one that meets it", function()
        local yield = require("crew.yield")
        local function scene(tiles)
            local crew, lead = trio()
            roaring(crew, lead)
            crew.ratios             = { [crew.map] = 0.1 }
            crew.onward             = { map = 7 }
            crew.route              = function(map) return map end
            yield.grounds[crew.map] = { { mobs = { { id = yield.site(crew.map).mobs[1].id, count = 10 } } } }
            scouted(crew)
            for id, tile in ipairs(tiles) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
            end
            bench.ready(crew)
            lead.hp    = 80
            local shot = false
            for _ = 1, 8 do
                crew.now = crew.now + 250
                bench.ready(crew)
                shot = shot or (crew.blast ~= nil and crew.blast.fire == true)
            end
            return shot
        end
        bench.equal(scene({ { 11, 10 }, { 10, 9 }, { 9, 10 } }), false, "three of ten: not even with its last breath")
        bench.equal(scene({ { 11, 10 }, { 10, 9 }, { 9, 10 }, { 10, 11 }, { 12, 10 }, { 10, 8 }, { 8, 10 }, { 12, 11 }, { 8, 9 }, { 9, 8 } }), true, "all ten: fired before it falls")
    end },
    { "the par of a ground follows the share of its mobs met so far, on the floors not seen yet as well", function()
        local yield  = require("crew.yield")
        local combat = require("crew.data.combat")
        local crew, lead = trio()
        roaring(crew, lead)
        local map    = crew.map
        local mobs   = { { id = yield.site(map).mobs[1].id, count = 10 } }
        crew.onward  = { map = 7 }
        crew.ratios  = {}
        yield.ground(map)
        yield.grounds[map] = { { map = map, mobs = mobs }, { map = 7, mobs = mobs } }
        bench.equal(tactics.par(crew, { delay = 1000 }, 0), 10 * combat.landed, "nothing met yet: the whole ground")
        crew.ratios = { [map] = 0.5 }
        bench.equal(tactics.par(crew, { delay = 1000 }, 0), 6.25 * combat.landed, "half of the mobs met here: the floors ahead lie between that and full")
        crew.ratios = { [map] = 0.5, [7] = 1 }
        bench.equal(tactics.par(crew, { delay = 1000 }, 0), 7.5 * combat.landed, "a floor already seen counts with its own share")
    end },
    { "a blast is never spent under the par of its ground, and is planned again once the crowd in reach meets it", function()
        local yield = require("crew.yield")
        local combat = require("crew.data.combat")
        local crew, lead = trio()
        roaring(crew, lead)
        crew.ratios             = { [crew.map] = 0.1 }
        crew.onward             = { map = 7 }
        crew.route              = function(map) return map end
        yield.grounds[crew.map] = { { mobs = { { id = yield.site(crew.map).mobs[1].id, count = 10 } } } }
        scouted(crew)
        for id, tile in ipairs({ { 11, 10 }, { 10, 9 }, { 9, 10 } }) do
            bench.mob(crew, id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
        end
        bench.ready(crew)
        for _ = 1, 40 do
            crew.now = crew.now + 250
            bench.ready(crew)
            bench.equal(crew.blast ~= nil and crew.blast.fire == true, false, "three of ten are not worth the cooldown")
        end
        bench.equal(crew.blast, nil, "so the plan is given up")
        local delay = lead.spells ~= nil and require("crew.data.spells").spells["포효검황"].delay * 1000
        bench.equal(tactics.par(crew, { delay = delay }, 0), 10 * combat.landed, "the par is the share of an average floor")
        bench.equal(tactics.par(crew, { delay = delay }, delay), 5 * combat.landed, "and falls with the time the plan took")
        for id, tile in ipairs({ { 12, 10 }, { 10, 8 }, { 8, 10 }, { 12, 11 } }) do
            bench.mob(crew, 10 + id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
        end
        bench.ready(crew)
        bench.equal(crew.blast ~= nil, true, "seven in reach: planned again")
        for _ = 1, 40 do
            crew.now = crew.now + 250
            bench.ready(crew)
        end
        bench.equal(crew.blast ~= nil and crew.blast.fire, true, "and fired")
    end },
    { "a gathering that ends under the par is fired where it stands when clearing the floor first would cost more than it lacks", function()
        local yield = require("crew.yield")
        local function scene(pace)
            local crew, lead = trio()
            roaring(crew, lead)
            crew.ratios             = { [crew.map] = 0.1 }
            crew.onward             = { map = 7 }
            crew.route              = function(map) return map end
            yield.grounds[crew.map] = { { mobs = { { id = yield.site(crew.map).mobs[1].id, count = 10 } } } }
            scouted(crew)
            for id, tile in ipairs({ { 11, 10 }, { 10, 9 }, { 9, 10 }, { 10, 11 } }) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
            end
            local site  = tactics.standing(crew, crew.map)
            local life  = tactics.clearing(site, 1) * tactics.present(tactics.survey(crew), site)
            crew.toiled = life * 1000
            crew.toil   = pace * 1000
            local fired = false
            for _ = 1, 40 do
                bench.ready(crew)
                fired    = fired or (crew.blast ~= nil and crew.blast.fire == true)
                crew.now = crew.now + 250
            end
            return fired
        end
        bench.equal(scene(1000), false, "a floor cleared in a second: kept for the next one")
        bench.equal(scene(180000), true, "one that takes the whole cooldown to clear: fired")
    end },
    { "the share of the damage halted while gathering is what only a blow at close range deals", function()
        local crew = trio()
        crew.bents = { lead = { near = 180, power = 200 }, mend = { near = 0, power = 40 } }
        bench.equal(tactics.halted(crew), 0.75, "a crew that mostly swings loses most of it")
        crew.bents = { lead = { near = 2, power = 200 } }
        bench.equal(tactics.halted(crew), 0.01, "one that casts from afar loses next to nothing")
        crew.bents = {}
        bench.equal(tactics.halted(crew), 1, "nothing known: all of it")
    end },
    { "with no floor left to save it for a blast is spent whatever the par", function()
        local yield = require("crew.yield")
        local crew, lead = trio()
        roaring(crew, lead)
        crew.ratios = { [crew.map] = 0.1 }
        yield.grounds[crew.map] = { { mobs = { { id = yield.site(crew.map).mobs[1].id, count = 10 } } } }
        scouted(crew)
        for id, tile in ipairs({ { 11, 10 }, { 10, 9 }, { 9, 10 } }) do
            bench.mob(crew, id, tile[1], tile[2], { damage = 100, dealt = { lead = 1 } })
        end
        bench.ready(crew)
        local fired = false
        for _ = 1, 40 do
            crew.now = crew.now + 250
            bench.ready(crew)
            fired = fired or (crew.blast ~= nil and crew.blast.fire == true)
        end
        bench.equal(fired, true, "three of ten are still worth more than nothing")
    end },
    { "a blast owner whose legs stand for a moment keeps its plan, and gives it up when it goes on standing", function()
        local yield = require("crew.yield")
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 13)
        roaring(crew, lead)
        crew.onward             = { map = 7 }
        crew.route              = function(map) return map end
        yield.grounds[crew.map] = { { mobs = { { id = yield.site(crew.map).mobs[1].id, count = 30 } } } }
        bench.mob(crew, 1, 11, 10, { damage = 100, dealt = { lead = 1 } })
        stocked(crew)
        bench.ready(crew)
        assert(crew.blast ~= nil, "no blast planned")
        crew.blast.tug = { mobs = 2, walk = 1, mates = 0, seal = 0, blow = 0, due = 0, next = 0 }
        crew.now       = crew.now + 3 * crew.blast.stride
        bench.ready(crew)
        bench.equal(crew.blast ~= nil, true, "a moment is no end")
        for _ = 1, 240 do
            crew.now = crew.now + crew.pace
            bench.ready(crew)
        end
        bench.equal(crew.blast, nil, "one mob in hand and no step on for a minute: given up")
    end },
    { "a blast owner swings at the mob its blow takes least from the blast, so the held mobs live to be struck", function()
        local crew, lead = trio()
        roaring(crew, lead)
        bench.mob(crew, 1, 11, 10, { hp = 100 })
        bench.mob(crew, 2, 9, 10, { hp = 100000000 })
        bench.ready(crew)
        crew.blast, crew.blaster = { spell = "포효검황", reach = { x = 8, y = 7 } }, "lead"
        lead.swing = 1000
        local mark = hands.spread(crew, lead, { swinging = true, wide = crew.mobs[1], aim = 2, rear = false })
        bench.equal(mark.wide.oid, 2, "the sturdy mob takes the swing")
        crew.blast = nil
        mark       = hands.spread(crew, lead, { swinging = true, wide = crew.mobs[1], aim = 2, rear = false })
        bench.equal(mark.wide.oid, 1, "no plan: the mark stands")
    end },
    { "a blast owner counts a mob that follows it out of sight as still coming, and not one that died", function()
        local crew, lead, mend, more = trio()
        roaring(crew, lead)
        crew.ratios = { [crew.map] = 0.1 }
        scouted(crew)
        for id, tile in ipairs({ { 11, 10 }, { 10, 9 }, { 9, 10 } }) do
            bench.mob(crew, id, tile[1], tile[2], { dealt = { lead = 1 } })
        end
        bench.ready(crew)
        bench.equal(crew.blast.coming, 3, "three beside it")
        crew.mobs[3], crew.lost[3] = nil, crew.now
        bench.ready(crew)
        bench.equal(crew.blast.coming, 3, "the lost one still comes")
        crew.mobs[2] = nil
        bench.ready(crew)
        bench.equal(crew.blast.coming, 2, "the dead one does not")
    end },
    { "a hurt striker holds its blast until healed full, and fires at once when the blows outrun the healing", function()
        local function scene(hp, damage, life)
            local crew, lead, mend, more = trio()
            roaring(crew, lead)
            crew.ratios = { [crew.map] = 0.1 }
            scouted(crew)
            for _, member in ipairs({ lead, mend, more }) do
                warded(crew, member)
            end
            lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
            for id, tile in ipairs({ { 11, 10 }, { 10, 9 }, { 9, 10 } }) do
                bench.mob(crew, id, tile[1], tile[2], { damage = type(damage) == "table" and damage[id] or damage, hp = life, max_hp = life })
            end
            mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
            bench.ready(crew)
            lead.hp = hp(lead)
            for id = 1, 3 do
                crew.mobs[id].dealt = { lead = 1 }
            end
            crew.blast = nil
            bench.ready(crew)
            lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
            return crew, lead
        end
        local crew, lead = scene(function(lead) return lead.max_hp end, 100)
        crew.now         = crew.blast.grew + crew.blast.stride
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "nothing rises at full health: fires after a step of the mobs")
        lead.buffs["파력무참진"] = crew.now + 2000
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "포효검황", "cast at full health")
        crew, lead = scene(function(lead) return lead.max_hp // 5 end, 100)
        crew, lead = scene(function(lead) return lead.max_hp // 5 end, 100)
        crew.now   = crew.blast.grew + crew.blast.stride - 1
        lead.hp    = lead.hp + lead.max_hp // 5
        bench.ready(crew)
        bench.equal(crew.blast.fire, false, "waits while the healing raises what it deals")
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell == "포효검황", false, "not cast while it rises")
        crew.now = crew.blast.grew + crew.blast.stride
        bench.ready(crew)
        bench.equal(crew.blast.fire, false, "still short of full health: holds")
        lead.hp = lead.max_hp
        bench.ready(crew)
        crew.now = crew.blast.grew + crew.blast.stride
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "fires once healed full")
        for _, case in ipairs({ { 0.999, true }, { 0.9, false } }) do
            crew, lead = scene(function(lead) return math.floor(lead.max_hp * case[1]) end, 100, 5000000)
            crew.now   = crew.blast.grew + crew.blast.stride
            bench.ready(crew)
            bench.equal(crew.blast.fire, case[2], "missing hp against a step of waiting at " .. case[1])
        end
        for _, case in ipairs({ { 0, false }, { 40000, true } }) do
            crew, lead = scene(function(lead) return math.floor(lead.max_hp * 0.95) end, 100, 5000000)
            crew.now   = crew.blast.grew + crew.blast.stride
            crew.harm  = 1e15
            bench.ready(crew)
            crew.now = crew.now + case[1]
            lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
            bench.ready(crew)
            bench.equal(crew.blast.fire, case[2], "a plan that hunts as fast as ever still delays its next blast after " .. case[1])
        end
        crew = scene(function(lead) return lead.max_hp // 5 end, 100000000)
        bench.equal(crew.blast.fire, true, "blows that outrun the healing leave nothing to wait for")
        for _, case in ipairs({ { { 600000, 100, 100 }, false }, { { 600000, 600000, 600000 }, true } }) do
            crew = scene(function(lead) return lead.max_hp // 5 end, case[1])
            bench.equal(crew.blast.fire, case[2], "each mob beside it is counted by its own blow")
        end
    end },
    { "a plan keeps its goal while ground is left to scout, is dropped once every post is scouted with no mob met, and the map keeps that share for the next plan", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 13)
        local more = bench.join(crew, "more", "poet4", 12, 13)
        roaring(crew, lead)
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        stocked(crew)
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.spell, "포효검황", "planned on a floor taken for full")
        local posts    = require("crew.field").posts(crew.field)
        local post     = posts[1]
        lead.x, lead.y = post.x, post.y
        crew.now       = crew.now + 1
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.goal > 0, #posts > 1, "a post reached with ground left: the goal stands")
        crew.now = crew.now + 1
        scouted(crew)
        crew.known.total = 0
        crew.now         = crew.now + 1
        bench.ready(crew)
        bench.equal(crew.blast, nil, "every post scouted with no mob met: dropped")
        bench.equal(crew.ratios[crew.map] < 0.1, true, "the share met is kept for the map")
        bench.ready(crew)
        bench.equal(crew.blast, nil, "and no plan stands on it again")
    end },
    { "a plan made on a floor taken for thin raises its goal once more mobs turn up, and never lowers it", function()
        local crew             = bench.crew(40, 40)
        local lead             = bench.join(crew, "lead", "warrior4", 13, 13)
        bench.join(crew, "mend", "poet4", 14, 14)
        roaring(crew, lead)
        crew.map, crew.entered = 1576, 0
        crew.ratios            = { [crew.map] = 0.3 }
        for id = 1, 3 do
            bench.mob(crew, id, 8 + id, 9, { damage = 100, dealt = { lead = 1 } })
        end
        bench.ready(crew)
        local thin = crew.blast.goal
        for id = 4, 24 do
            bench.mob(crew, id, 3 + id % 8, 14 + id // 4, { damage = 100, dealt = { lead = 1 } })
        end
        crew.now = crew.now + crew.pace
        bench.ready(crew)
        local full = crew.blast.goal
        bench.equal(full > thin, true, "raised: " .. thin .. " to " .. full)
        crew.known.total = 0
        crew.now         = crew.now + crew.pace
        bench.ready(crew)
        bench.equal(crew.blast.goal >= full, true, "never lowered")
    end },
    { "a gathering striker looks for more mobs only on ground nobody has seen, and a floor found thin stays thin for the next plan", function()
        local tactics    = require("crew.tactics")
        local crew       = bench.crew(40, 40)
        local lead       = bench.join(crew, "lead", "warrior4", 13, 13)
        bench.join(crew, "mend", "poet4", 14, 14)
        roaring(crew, lead)
        crew.map, crew.entered = 1576, 0
        for id = 1, 12 do
            bench.mob(crew, id, 8 + id % 8, 8 + id // 2, { damage = 100, dealt = { lead = 1 } })
        end
        bench.ready(crew)
        assert(crew.blast ~= nil and crew.blast.post ~= nil, "no plan with ground to see")
        local known       = crew.known
        local near, whole = nil, known.unseen
        for x = 13, 1, -1 do
            lead.x, crew.now = x, crew.now + crew.pace
            bench.ready(crew)
            near = math.max(near or 0, crew.blast ~= nil and crew.blast.fresh or 0)
        end
        bench.equal(near < 1, true, "a step is worth the ground it shows, not the whole floor shared over the steps left: " .. near)
        for y = 0, 39, 7 do
            for x = 0, 39, 8 do
                tactics.reveal(crew.field, known.shown, known.shown, x, y)
            end
        end
        known.count = 40 * 40
        crew.now    = crew.now + crew.pace
        bench.ready(crew)
        bench.equal(known.unseen < whole, true, "less ahead once seen")
        bench.equal(crew.blast == nil or crew.blast.seek == false, true, "nothing left to look for")
        crew.blast, crew.spared = nil, {}
        crew.now                = crew.now + crew.pace
        bench.ready(crew)
        bench.equal(crew.blast == nil or crew.blast.seek == false, true, "a plan begun again does not take the floor for full")
    end },
    { "a gathering striker whose legs keep choosing to stand over walking on stops seeking", function()
        local crew  = bench.crew(40, 40, nil, { { 0, 10, false, 7 }, { 20, 10 } })
        local lead  = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend  = bench.join(crew, "mend", "poet4", 10, 13)
        local more  = bench.join(crew, "more", "poet4", 12, 13)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        roaring(crew, lead)
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        bench.mob(crew, 1, 11, 10, { dealt = { lead = 1 } })
        stocked(crew)
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.seek, true, "seeking")
        crew.blast.tug = { mobs = 1, walk = 2, mates = 0, seal = 0, blow = 0, due = 0, next = 0 }
        crew.now       = crew.now + 3 * crew.blast.stride
        bench.ready(crew)
        bench.equal(crew.blast.seek, true, "stands though walking on gains more: still seeking")
        crew.blast.tug.mobs = 3
        bench.ready(crew)
        bench.equal(crew.blast.seek, true, "stands for a moment though walking on loses more: still seeking")
        for _ = 1, 240 do
            crew.now = crew.now + crew.pace
            bench.ready(crew)
        end
        bench.equal(crew.blast ~= nil and crew.blast.seek == true, false, "no nearer for a minute: done seeking")
    end },
    { "a gathering striker that stands goes on for the mobs on their way, and not for one that steps in and out at the edge", function()
        local tactics = require("crew.tactics")
        bench.equal(tactics.surplus({ 1000, 2000 }, 0, 100, 0.09) > 0, true, "two mobs worth their two seconds")
        bench.equal(tactics.surplus({ 1000, 2000 }, 0, 100, 0.2) > 0, false, "the wait costs more than they add")
        bench.equal(tactics.surplus({ 1000 }, 1, 100, 0.01) > 0, false, "one coming back only makes up for the one that left")
        bench.equal(tactics.surplus({ 5000, 1000 }, 1, 100, 0.01) > 0, true, "one more than ever held")
        bench.equal(tactics.surplus({}, 0, 100, 0) > 0, false, "none on its way")
    end },
    { "a mob that follows a gathering striker is due by the steps it has left, and late once it has not come nearer in that time", function()
        local tactics    = require("crew.tactics")
        local crew, lead = trio()
        local mob        = bench.mob(crew, 1, 20, 10, { dealt = { lead = 1 }, period = 1000 })
        bench.ready(crew)
        local kept  = { first = { [1] = true }, bound = { [1] = true } }
        local reach = { x = 8, y = 7 }
        local start = crew.now
        bench.equal(tactics.trails(crew, kept, lead, reach)[1], 3000, "two steps off, and the one it is about to take")
        crew.now          = start + 5000
        local times, late = tactics.trails(crew, kept, lead, reach)
        bench.equal(#times == 0 and late, 1, "no nearer for five seconds: late")
        lead.x      = 11
        times, late = tactics.trails(crew, kept, lead, reach)
        bench.equal(#times == 0 and late, 1, "the striker's own step brings no mob nearer")
        crew.now, mob.x = start + 6000, 19
        bench.equal(#tactics.trails(crew, kept, lead, reach), 0, "in reach: no longer on its way")
        crew.now, mob.x = start + 7000, 22
        tactics.trails(crew, kept, lead, reach)
        crew.mobs[1], crew.lost[1] = nil, crew.now
        bench.equal(#tactics.trails(crew, kept, lead, reach), 1, "out of sight and following: still on its way")
        crew.lost[1] = nil
        bench.equal(#tactics.trails(crew, kept, lead, reach), 0, "dead")
    end },
    { "a mob that chases a mate comes with that mate, and not while the mate is boxed in", function()
        local tactics          = require("crew.tactics")
        local crew, lead, mend = trio()
        lead.x, mend.x, mend.y = 5, 20, 10
        local kept             = { first = { [1] = true }, bound = {} }
        bench.mob(crew, 1, 22, 10, { period = 1000 })
        bench.ready(crew)
        local times, _, tows = tactics.trails(crew, kept, lead, { x = 8, y = 7 })
        bench.equal(#times, 0, "not the caster's own")
        bench.equal(#(tows.mend or {}), 1, "brought by the mate")
        for id, at in ipairs({ { 21, 10 }, { 19, 10 }, { 20, 9 }, { 20, 11 } }) do
            bench.mob(crew, 1 + id, at[1], at[2], { period = 1000 })
        end
        bench.ready(crew)
        times, _, tows = tactics.trails(crew, kept, lead, { x = 8, y = 7 })
        bench.equal(#times + #(tows.mend or {}), 0, "a boxed mate brings none")
    end },
    { "a mate on an errand keeps it past the mobs that chase others, not past those that would close in on it", function()
        local tactics          = require("crew.tactics")
        local crew, lead, mend, more = trio()
        bench.ready(crew)
        local map              = crew.field
        local known            = { shown = {}, density = 1, share = 1 }
        crew.known             = known
        crew.scouted           = crew.scouted or {}
        lead.x, lead.y         = 3, 3
        mend.x, mend.y         = 6, 3
        local kept             = { reach = { x = 8, y = 7 }, floor = { slow = 1000 } }
        local route            = { lead.y * map.width + lead.x }
        local function trips(tows)
            local found = {}
            for _, trip in ipairs(tactics.trips(crew, kept, lead, tows or {}, { route = route, noted = {}, bared = {}, paces = {} })) do
                if trip.name == mend.name then
                    found[trip.post] = trip
                end
            end
            return found
        end
        local far, post = nil, nil
        for index, trip in pairs(trips()) do
            if far == nil or trip.gap > far.gap then
                far, post = trip, index
            end
        end
        kept.errands = { [mend.name] = { post = post, at = crew.now, gap = far.gap } }
        bench.equal(trips()[post].bound, true, "already on its way")
        local place = field.posts(map)[post]
        bench.mob(crew, 1, place.x, place.y - 1, { period = 100 })
        bench.ready(crew)
        crew.known           = known
        local follows, owner = tactics.follows, more
        tactics.follows      = function(_, _, member) return member == owner end
        local other          = trips()[post]
        owner                = mend
        local own            = trips({ [mend.name] = { 1000 } })[post]
        tactics.follows      = follows
        bench.equal(other ~= nil, true, "a mob that chases another mate does not close the way")
        bench.equal(own, nil, "a mob that chases the mate gets to the way first")
    end },
    { "a mate that gets to the mobs on the way of the caster sooner than it does saves the wait for them", function()
        local tactics = require("crew.tactics")
        local crew    = trio()
        bench.ready(crew)
        local map     = crew.field
        local noted   = {}
        local shown   = tactics.reveal(map, {}, noted, 17, 10, 40)
        local walk    = { route = {}, noted = noted, bared = { [40] = shown }, paces = { 40, 40 } }
        local spared  = tactics.spares(walk, map, 17, 10)
        bench.equal(spared[1] ~= nil and spared[2] ~= nil, true, "both are at the place the mate goes to")
        local dues    = { 20000, 20000 }
        local task    = { mend = { after = 8000, count = 2, spared = spared } }
        local all     = tactics.joined({}, {}, task, dues)
        bench.equal(#all, 2, "no mob is counted twice")
        bench.equal(math.max(table.unpack(all)), 8000, "they come with the mate")
        bench.equal(#tactics.joined({}, {}, {}, dues), 2, "the caster meets them when nobody is sent")
        task.mend.after = 30000
        bench.equal(math.max(table.unpack(tactics.joined({}, {}, task, dues))), 20000, "a mate that got late does not hold back what the caster meets first")
    end },
    { "a mate that drags mobs is not sent on when its herd would come later for it than the errand adds", function()
        local tactics = require("crew.tactics")
        local tasks   = { mend = { after = 9000, count = 1 } }
        local own     = { mend = { 2000, 2000, 3000 } }
        bench.equal(#tactics.joined({ 1000 }, own, {}, {}), 4, "its herd counts without an errand")
        local sent = tactics.joined({ 1000 }, own, tasks, {})
        table.sort(sent)
        bench.equal(sent[2], 9000, "the herd comes home with the errand")
        bench.equal(#sent, 5, "and brings one more")
        bench.equal(tactics.surplus(tactics.joined({ 1000 }, own, {}, {}), 0, 100, 0.05) > tactics.surplus(sent, 0, 100, 0.05), true, "home now is worth more")
        bench.equal(tactics.surplus(tactics.joined({ 1000 }, {}, {}, {}), 0, 100, 0.005) < tactics.surplus(tactics.joined({ 1000 }, {}, tasks, {}), 0, 100, 0.005), true,
            "an empty-handed mate goes")
    end },
    { "a paralysed follower is due once it wakes", function()
        local tactics    = require("crew.tactics")
        local crew, lead = trio()
        local mob        = bench.mob(crew, 1, 20, 10, { dealt = { lead = 1 }, period = 1000 })
        bench.ready(crew)
        mob.still = crew.now + 4000
        bench.equal(tactics.trails(crew, { first = { [1] = true }, bound = { [1] = true } }, lead, { x = 8, y = 7 })[1], 7000,
            "four seconds, two steps and the one it is about to take")
    end },
    { "a gathering owner whose held mobs are all paralysed goes by the step of its mobs", function()
        local crew, lead = trio()
        roaring(crew, lead)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        bench.mob(crew, 1, 11, 10, { damage = 100, dealt = { lead = 1 } })
        crew.mobs[1].marks = { ["마비"] = crew.now + 100000 }
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.stride, crew.mobs[1].period, "the step is the mob's, paralysed or not")
        crew.now = crew.now + 2 * crew.pace
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.stride, crew.mobs[1].period, "stood two of the owner's own steps: the plan stands")
    end },
    { "a gathering striker walks to the door onward, and once there to a post not visited since it entered, not standing boxed at the door", function()
        local crew  = bench.crew(40, 40, nil, { { 39, 10, false, 7 }, { 20, 10 } })
        local lead  = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend  = bench.join(crew, "mend", "poet4", 10, 13)
        local more  = bench.join(crew, "more", "poet4", 12, 13)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        roaring(crew, lead)
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        bench.mob(crew, 1, 11, 10, { dealt = { lead = 1 } })
        stocked(crew)
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.way ~= nil and crew.blast.post == nil and crew.blast.trail.steps[10 * 40 + 38], 0, "the door first")
        lead.x, crew.mobs[1].x = 38, 37
        mend.x, more.x         = 36, 37
        crew.now               = crew.now + 1
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.post ~= nil and crew.blast.boxed == nil, true, "at the door: a post, not boxed")
    end },
    { "a gathering striker keeps the mob it walks for once in reach until it follows, and never walks for one a mate holds", function()
        local crew  = bench.crew(41, 21, nil, { { 0, 10, false, 7 } })
        local lead  = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend  = bench.join(crew, "mend", "poet4", 10, 13)
        local more  = bench.join(crew, "more", "poet4", 12, 13)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        roaring(crew, lead)
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        bench.mob(crew, 1, 11, 10, { dealt = { lead = 1 } })
        bench.ready(crew)
        local reach = crew.blast.reach.x
        bench.mob(crew, 2, 10 + reach + 1, 14, { dealt = { mend = 1 }, hp = 1999999 })
        crew.now = crew.now + 1
        bench.ready(crew)
        bench.equal(crew.blast.trail.oid, nil, "one a mate holds is left")
        crew.mobs[2] = nil
        bench.mob(crew, 3, 10 + reach + 1, 14, { hp = 1999999 })
        crew.now = crew.now + 1
        bench.ready(crew)
        bench.equal(crew.blast.trail.oid, nil, "one a mate sees is left for that mate to bring")
        mend.x, more.x = 9, 9
        crew.now       = crew.now + 1
        bench.ready(crew)
        bench.equal(crew.blast.trail.oid, 3, "walks for the mob out of reach that no mate sees")
        bench.mob(crew, 4, 1, 3, { hp = 1999999 })
        lead.x   = 11
        crew.now = crew.now + 1
        bench.ready(crew)
        bench.equal(crew.blast.trail.oid, 3, "in reach but not following: still its target")
        crew.mobs[3].dealt = { lead = 1 }
        crew.now           = crew.now + 1
        bench.ready(crew)
        bench.equal(crew.blast.trail.oid ~= 3, true, "let go once it follows")
    end },
    { "a warrior whose cone is ready steps as it does while the cone cools down, whatever follows it", function()
        local function walk(cooling)
            local crew  = bench.crew(41, 21, nil, { { 0, 10, false, 7 } })
            local lead  = bench.join(crew, "lead", "warrior4", 30, 10)
            crew.map    = 1825
            crew.onward = { map = 7 }
            crew.route  = function(map)
                return map
            end
            bench.join(crew, "mend", "poet4", 31, 10)
            for spell in pairs(lead.spells) do
                lead.ready[spell] = crew.now + 1000000
            end
            if cooling == false then
                lead.ready["극'백호참"] = nil
            end
            for id = 1, 14 do
                bench.mob(crew, id, 23 + (id - 1) % 7, 13 + (id - 1) // 7, { damage = 100, dealt = { lead = 1 } })
            end
            crew.harm, crew.fought = 1000, 10000
            bench.ready(crew)
            local poise = hands.poised(crew, lead, crew.orders.lead)[1]
            bench.equal(poise ~= nil, cooling == false, "the cone is ready")
            bench.equal(cooling or (poise.lean > 0 and poise.lean < 1), true, "more mobs than its tiles, not enough to resolve")
            local step = require("crew.legs").engage(crew, lead, crew.orders.lead)
            return step
        end
        bench.equal(walk(false), walk(true), "no walk for more mobs")
    end },
    { "a blast that fades with distance is held while mobs in reach close in, and one that does not is not", function()
        for _, case in ipairs({ { "포효검황", { { 17, 9 }, { 17, 10 }, { 17, 11 } }, true }, { "포효검황", { { 11, 10 }, { 10, 9 }, { 9, 10 } }, false }, { "혈겁만파", { { 15, 9 }, { 15, 10 }, { 15, 11 } }, false } }) do
            local crew, lead, mend, more = trio()
            roaring(crew, lead)
            crew.ratios = { [crew.map] = 0.1 }
            lead.spells["포효검황"], lead.spells["혈겁만파"] = nil, nil
            lead.spells[case[1]] = true
            for _, member in ipairs({ lead, mend, more }) do
                warded(crew, member)
            end
            lead.spells["진백호령"], mend.spells["파력무참"] = true, true
            scouted(crew)
            for id, tile in ipairs(case[2]) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, hp = 100000000, max_hp = 100000000, dealt = { lead = 1 } })
            end
            mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
            lead.buffs["파력무참진"] = crew.now + 60000
            bench.ready(crew)
            crew.now = crew.blast.grew + crew.blast.stride
            bench.ready(crew)
            local said = case[1] .. " at " .. case[2][1][1]
            bench.equal(crew.blast.fire, true, said .. ": decided")
            bench.equal(crew.blast.hold, case[3], said .. ": held")
            bench.equal((hands.act(crew, lead, crew.orders.lead) or {}).spell == "진백호령", case[3] == false, said .. ": begun")
        end
    end },
    { "a firing striker's swell comes from the healer that can lay it soonest, which walks up, and it fires without one that nobody can bring", function()
        local legs  = require("crew.legs")
        local sides = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
        local wall  = {}
        for index = -4, 4 do
            for _, tile in ipairs({ { index, -4 }, { index, 4 }, { -4, index }, { 4, index } }) do
                wall[#wall + 1] = { 14 + tile[1], 14 + tile[2] }
            end
        end
        local cases = {
            { at = { 4, 3 }, lays = true },
            { at = { 6, 0 }, lays = true },
            { at = { -5, 5 }, lays = true },
            { at = { 6, 0 }, lays = false, walls = wall },
        }
        for _, case in ipairs(cases) do
            local crew = bench.crew(29, 29, case.walls)
            local lead = bench.join(crew, "lead", "warrior4", 14, 14)
            local mend = bench.join(crew, "mend", "poet4", 14, 13)
            local more = bench.join(crew, "more", "poet4", 14 + case.at[1], 14 + case.at[2])
            local said = string.format("from %d,%d%s", case.at[1], case.at[2], case.walls ~= nil and " walled off" or "")
            roaring(crew, lead)
            crew.ratios = { [crew.map] = 0.1 }
            for _, member in ipairs({ lead, mend, more }) do
                warded(crew, member)
            end
            lead.spells["진백호령"], mend.spells["파력무참"], more.spells["파력무참"] = true, true, true
            mend.ready["파력무참"] = crew.now + 110000
            scouted(crew)
            for id, tile in ipairs({ { 15, 14 }, { 14, 15 }, { 13, 14 } }) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, hp = 100000000, max_hp = 100000000, dealt = { lead = 1 }, cursed = true })
            end
            bench.ready(crew)
            crew.now = crew.blast.grew + crew.blast.stride
            bench.ready(crew)
            bench.equal(crew.blast.fire, true, said .. ": decided")
            bench.equal(crew.blast.hold, case.lays, said .. ": waits only for a swell that can come")
            local laid = false
            for _ = 1, 16 do
                local action = hands.act(crew, more, crew.orders.more) or {}
                if action.spell == "파력무참" then
                    laid = math.abs(more.x - lead.x) <= 3 and math.abs(more.y - lead.y) <= 3
                    break
                elseif action.kind == "cast" and action.target == nil then
                    more.ready[action.spell], more.buffs[action.spell] = crew.now + 1000000, crew.now + 1000000
                end
                local side = legs.follow(crew, more, crew.orders.more)
                if side ~= nil then
                    more.x, more.y = more.x + sides[side][1], more.y + sides[side][2]
                end
                crew.now = crew.now + crew.pace
                bench.ready(crew)
            end
            bench.equal(laid, case.lays, said .. ": laid within its reach")
        end
    end },
    { "a firing striker under the swell does not wait for the swell again", function()
        for _, worn in ipairs({ true, false }) do
            local crew = bench.crew(29, 29)
            local lead = bench.join(crew, "lead", "warrior4", 14, 14)
            local mend = bench.join(crew, "mend", "poet4", 14, 13)
            roaring(crew, lead)
            crew.ratios = { [crew.map] = 0.1 }
            for _, member in ipairs({ lead, mend }) do
                warded(crew, member)
            end
            lead.spells["진백호령"], mend.spells["파력무참"] = true, true
            scouted(crew)
            for id, tile in ipairs({ { 15, 14 }, { 14, 15 }, { 13, 14 } }) do
                bench.mob(crew, id, tile[1], tile[2], { damage = 100, hp = 100000000, max_hp = 100000000, dealt = { lead = 1 }, cursed = true })
            end
            bench.ready(crew)
            crew.now = crew.blast.grew + crew.blast.stride
            mend.ready["파력무참"], mend.buffs["파력무참"] = crew.now + 110000, crew.now + 35000
            lead.buffs["파력무참진"] = worn and crew.now + 2000 or nil
            lead.hp = lead.max_hp * 99 // 100
            bench.ready(crew)
            bench.equal(crew.blast.fire, true, tostring(worn) .. ": decided")
            bench.equal(crew.blast.hold, worn == false, tostring(worn) .. ": waits only for a swell it does not have")
        end
    end },
    { "a firing striker still waits while the mobs behind the ones beside it can close in", function()
        for _, case in ipairs({ { rows = 1, waits = true }, { rows = -1, waits = false } }) do
            local crew = bench.crew(29, 29)
            local lead = bench.join(crew, "lead", "warrior4", 14, 14)
            local mend = bench.join(crew, "mend", "poet4", 14, 20)
            local yield = require("crew.yield")
            crew.map = 1330
            yield.ground(crew.map)
            yield.grounds[crew.map] = {}
            crew.ratios = { [crew.map] = 0.1 }
            lead.spells["혈겁만파"], lead.spells["포효검황"] = nil, true
            lead.ready["극'백호참"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
            for _, member in ipairs({ lead, mend }) do
                warded(crew, member)
            end
            lead.spells["진백호령"], mend.spells["파력무참"] = true, true
            scouted(crew)
            local tiles = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }
            for side = 1, -1, -2 do
                for row = -case.rows, case.rows do
                    tiles[#tiles + 1] = { 2 * side, row }
                end
            end
            for id, tile in ipairs(tiles) do
                bench.mob(crew, id, lead.x + tile[1], lead.y + tile[2], { damage = 100, hp = 100000000, max_hp = 100000000, dealt = { lead = 1 }, cursed = true })
            end
            bench.ready(crew)
            crew.now = crew.blast.grew + crew.blast.stride
            mend.ready["파력무참"], mend.buffs["파력무참"] = crew.now + 110000, crew.now + 35000
            lead.buffs["파력무참진"] = crew.now + 2000
            bench.ready(crew)
            bench.equal(crew.blast.fire, true, case.rows .. ": decided")
            bench.equal(crew.blast.hold, case.waits, case.rows .. ": waits only while they can come closer")
        end
    end },
    { "a blow taken while gathering costs a blast only the health its healers cannot give back before it is cast", function()
        local crew = bench.crew(29, 29)
        local lead = bench.join(crew, "lead", "warrior4", 14, 14)
        local mend = bench.join(crew, "mend", "poet4", 14, 13)
        roaring(crew, lead)
        crew.ratios = { [crew.map] = 0.5 }
        for _, member in ipairs({ lead, mend }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], mend.spells["파력무참"] = true, true
        local packed = {}
        for id = 1, 3 do
            packed[id] = bench.mob(crew, id, 16, 12 + id, { damage = 100000, hp = 100000000, max_hp = 100000000, dealt = { lead = 1 }, cursed = true })
        end
        bench.ready(crew)
        bench.equal(crew.blast.seek, true, "still gathering")
        bench.equal(crew.blast.dent, 0, "healed back in time")
        local order = crew.orders.lead
        bench.equal(tactics.dented(crew, order.blasts[1], lead, order, 0, packed, { rest = 0, mana = lead.mp }) > 0, true, "no time left to heal")
    end },
    { "a blow costs a blast nothing while the mobs worth waiting for give the healers time, though enough are held already", function()
        local crew = bench.crew(41, 41)
        local lead = bench.join(crew, "lead", "warrior4", 20, 20)
        local mend = bench.join(crew, "mend", "poet4", 20, 19)
        roaring(crew, lead)
        crew.ratios = { [crew.map] = 0.1 }
        for _, member in ipairs({ lead, mend }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], mend.spells["파력무참"] = true, true
        for id = 1, 12 do
            bench.mob(crew, id, 22 + (id - 1) % 3, 18 + (id - 1) // 3, { damage = 500000, hp = 100000000, max_hp = 100000000, dealt = { lead = 1 }, cursed = true })
        end
        bench.ready(crew)
        bench.equal(crew.blast.held, 12, "held")
        bench.equal(crew.blast.seek, true, "still gathering")
        bench.equal(crew.blast.dent, 0, "healed back before the wait is over")
    end },
    { "a firing striker waits for its health only when it really climbs", function()
        for _, case in ipairs({ { share = 0.1, waits = true }, { share = 0.7, waits = false } }) do
            local crew, lead, mend, more = trio()
            roaring(crew, lead)
            crew.ratios = { [crew.map] = 0.1 }
            for _, member in ipairs({ lead, mend, more }) do
                warded(crew, member)
            end
            lead.spells["진백호령"], mend.spells["파력무참"] = true, true
            scouted(crew)
            local around = { { 1, 0 }, { 0, 1 }, { -1, 0 } }
            for id, tile in ipairs(around) do
                bench.mob(crew, id, lead.x + tile[1], lead.y + tile[2], { damage = 100, hp = 100000000, max_hp = 100000000, dealt = { lead = 1 }, cursed = true })
            end
            bench.ready(crew)
            crew.now = crew.blast.grew + crew.blast.stride
            mend.ready["파력무참"], mend.buffs["파력무참"] = crew.now + 110000, crew.now + 35000
            lead.buffs["파력무참진"] = crew.now + 2000
            bench.ready(crew)
            local order = crew.orders.lead
            local blow  = case.share * order.cure * crew.mobs[1].period / #around
            for id in ipairs(around) do
                crew.mobs[id].damage = 100 * blow // order.blow
            end
            lead.hp = lead.max_hp // 2
            bench.ready(crew)
            local told = string.format("hit for %.2f of the healing", #around * crew.orders.lead.blow / crew.mobs[1].period / crew.orders.lead.cure)
            bench.equal(crew.blast.fire, true, told .. ": decided")
            bench.equal(crew.blast.hold, case.waits, told .. ": waits only while its health climbs")
        end
    end },
    { "the blast is gathered for, then cast under both buffs, and the buffs are kept for it", function()
        local crew, lead, mend, more = trio()
        roaring(crew, lead)
        crew.ratios = { [crew.map] = 0.1 }
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        bench.mob(crew, 1, 11, 10, { damage = 100 })
        bench.mob(crew, 2, 15, 10, { damage = 100 })
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.spell, "포효검황", "planned")
        bench.equal(crew.blast.fire, false, "gathering")
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "백열장", "draws a mob that is not drawn yet")
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "백열장", "and the next")
        bench.equal(hands.act(crew, lead, crew.orders.lead).kind, "swing", "no strike that costs hp while gathering")
        scouted(crew)
        crew.mobs[2].x = 12
        bench.ready(crew)
        bench.equal(crew.blast.fire, false, "waits while the mob comes")
        crew.now = crew.blast.grew + crew.blast.stride
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "fires once no more comes")
        bench.equal(crew.firing, true, "the crew knows")
        lead.x, lead.y = 10, 12
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "파력무참", "the healer swells first")
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "the striker waits for it")
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        bench.ready(crew)
        bench.equal((hands.act(crew, lead, crew.orders.lead) or {}).spell ~= "진백호령", true, "its own buff waits until the swell is on it")
        lead.buffs["파력무참진"] = crew.now + 2000
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "진백호령", "then its own buff")
        lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
        lead.buffs["파력무참진"] = nil
        bench.ready(crew)
        bench.equal((hands.act(crew, lead, crew.orders.lead) or {}).spell ~= "포효검황", true, "the blast waits out a gap in the swell")
        lead.buffs["파력무참진"] = crew.now + 2000
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action.spell, "포효검황", "then the blast")
        bench.equal(action.count, 2, "on both")
        lead.ready["포효검황"], lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 50000, nil, nil
        lead.ready["혈겁만파"] = crew.now + 50000
        lead.x, lead.y = 10, 10
        bench.ready(crew)
        bench.equal(crew.blast, nil, "no plan while the blast cools")
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "백호참", "the buff is kept for a blast due within its cooldown")
        mend.buffs["파력무참"], mend.ready["파력무참"] = nil, nil
        bench.mob(crew, 3, 11, 10, { damage = 100 })
        bench.ready(crew)
        bench.equal((hands.act(crew, mend, crew.orders.mend) or {}).spell ~= "파력무참", true, "the only swell ready is kept for the blast too")
        more.spells["파력무참"] = true
        crew.assigned = nil
        bench.ready(crew)
        bench.equal(crew.keeper, "mend", "the first kept for the blast")
        bench.equal(hands.act(crew, more, crew.orders.more).spell, "파력무참", "with a second one ready that one is spent on the fight")
    end },
    { "a mob four tiles straight ahead with the lane clear is pulled in, then leapt at while the pull cools", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 14, 10)
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action.spell, "초혼비무", "pull first")
        bench.equal(action.face, 2, "faces the mob")
        lead.ready["초혼비무"] = crew.now + 30000
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "쇄혼비무", "leap while the pull cools")
        lead.ready["쇄혼비무"] = crew.now + 30000
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "both cooling")
    end },
    { "no pull at a mob due to act within a step, since it may stand elsewhere when the cast lands", function()
        local crew, lead = trio()
        local mob        = bench.mob(crew, 1, 14, 10)
        mob.acted        = crew.now - mob.period + crew.pace
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell == "초혼비무", false, "about to move")
        mob.acted = crew.now
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "초혼비무", "just moved")
    end },
    { "a pull the server refused is not cast again from the same tile at the same mob until one of them moves", function()
        local crew, lead = trio()
        local mob        = bench.mob(crew, 1, 14, 10)
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action.spell, "초혼비무", "pull")
        lead.missed  = action.lane
        local second = hands.act(crew, lead, crew.orders.lead)
        bench.equal(second ~= nil and second.spell == "초혼비무", false, "not the refused pull again")
        lead.missed.my = mob.y + 1
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "초혼비무", "again once the mob stands elsewhere")
    end },
    { "no pull through an occupied lane, at another distance, or off the line", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 14, 10)
        bench.mob(crew, 2, 12, 10)
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "mob in the lane")
        crew.mobs[2] = nil
        crew.mobs[1].x = 13
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "three tiles off")
        crew.mobs[1].x, crew.mobs[1].y = 14, 11
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "off the line")
    end },
    { "a striker without a ranged attack draws nothing", function()
        local crew, lead = trio()
        bench.mob(crew, 2, 14, 11)
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead), nil, "action")
    end },
    { "the healer told to raise casts the raise on the fallen before its wards", function()
        local crew, lead, mend = trio()
        lead.dead              = true
        bench.ready(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action.spell, "부활", "spell")
        bench.equal(action.target, "lead", "target")
    end },
    { "a raise waits while a living member is about to die", function()
        local crew, lead, mend, more = trio()
        lead.dead                    = true
        warded(crew, mend)
        warded(crew, more)
        more.hp = 1
        bench.mob(crew, 1, 12, 14)
        bench.mob(crew, 2, 13, 13)
        bench.ready(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        assert(action.spell ~= "부활", "raised while a member was dying")
    end },
    { "a raise of a fallen healer goes ahead of the heals when its heals make the dying member last longer, and waits when the member falls before they come", function()
        local crew, lead, mend, more = trio()
        more.dead                    = true
        more.mp                      = 0
        warded(crew, mend)
        warded(crew, lead)
        for id, at in ipairs({ { 10, 9 }, { 9, 10 }, { 11, 10 } }) do
            bench.mob(crew, id, at[1], at[2], { dealt = { lead = 1 } })
        end
        local raised = false
        for tenth = 1, 9 do
            lead.hp = lead.max_hp * tenth / 10
            bench.ready(crew)
            local action = hands.act(crew, mend, crew.orders.mend)
            raised       = raised or (lead.peril < crew.pace * crew.horizon and action ~= nil and action.spell == "부활")
        end
        bench.equal(raised, true, "raised the healer while the striker was dying")
        lead.hp = 1
        bench.ready(crew)
        assert(hands.act(crew, mend, crew.orders.mend).spell ~= "부활", "raised while the striker falls to the next blow")
    end },
    { "a raise is held while a mob beside the body would strike before the heals make it stand a blow", function()
        local crew, lead, mend = trio()
        lead.dead              = true
        bench.mob(crew, 1, 11, 10, { acted = crew.now - 700 })
        bench.ready(crew)
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp), true, "doomed")
        local action = hands.act(crew, mend, crew.orders.mend)
        assert(action == nil or action.spell ~= "부활", "raised beside a mob")
    end },
    { "a raise is held when the mob that just felled the body strikes again before the raise lands and a heal follows", function()
        local crew, lead, mend = trio()
        lead.dead              = true
        local mob              = bench.mob(crew, 1, 11, 10)
        mob.acted              = crew.now - mob.period // 6
        bench.ready(crew)
        hands.raised.mend = nil
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp, "mend"), true, "doomed")
        mob.still = crew.now + mob.period * 4
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp, "mend"), false, "a mob held still that long")
        mob.still         = nil
        hands.raised.mend = { lands = crew.beat, stands = mob.period * 4 }
        mob.acted         = crew.now - 1
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp, "mend"), true, "the time its last raise took to stand")
        hands.raised.mend = nil
    end },
    { "a healer of a crew lying dead whole that has one raise left weighs the time to its first heal, not a time without end", function()
        local crew, lead, mend, more           = trio()
        mend.spells["부활"], more.spells["부활"] = true, nil
        local raise                            = magic.spells["부활"].mp
        for _, member in pairs(crew.members) do
            member.dead, member.hp, member.dry = true, 0, true
        end
        mend.mp, more.mp = raise, 0
        mend.buried      = { x = mend.x, y = mend.y }
        local mob        = bench.mob(crew, 1, mend.x + 7, mend.y)
        bench.ready(crew)
        hands.raised.mend = nil
        bench.equal(crew.rising.mend, "mend", "it raises itself")
        bench.equal((hands.run(crew, mend, crew.orders.mend) or {}).spell, "부활", "a mob too far to reach it before the heals does not hold it")
        mob.x = mend.x + 2
        bench.equal(hands.run(crew, mend, crew.orders.mend), nil, "one that reaches it does")
        mob.x, mend.buried = mend.x + 7, { x = mend.x, y = mend.y - 9 }
        bench.equal(hands.run(crew, mend, crew.orders.mend), nil, "and so does a long walk to the corpse")
        mend.buried = nil
        bench.equal(hands.run(crew, mend, crew.orders.mend), nil, "with nothing to refill by it waits for an empty view")
        mend.buried, more.dead, more.hp = { x = mend.x, y = mend.y }, false, more.max_hp
        more.x, more.y                  = mend.x - 9, mend.y
        bench.ready(crew)
        bench.equal(hands.dooms(crew, mend, 0, "mend"), 1, "with a member alive nothing changes")
    end },
    { "a fallen member whose raise a mob beside it holds walks to where its raiser can raise it at once", function()
        local crew, lead, mend = trio()
        lead.dead              = true
        bench.mob(crew, 1, 11, 10, { acted = crew.now - 700 })
        bench.ready(crew)
        local steps = 0
        for _ = 1, field.RADIUS do
            local direction = legs.run(crew, lead, crew.orders.lead)
            if direction == nil then
                break
            end
            lead.x, lead.y = field.walk(crew.field, lead.x, lead.y, direction)
            steps          = steps + 1
            bench.ready(crew)
        end
        assert(steps > 0, "stayed beside the mob")
        bench.equal(hands.doomed(crew, lead, hands.mending(mend, crew.orders.mend)), false, "doomed where it stopped")
        bench.equal(field.sees(crew.field, mend.x, mend.y, lead.x, lead.y), true, "in the raiser's sight")
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "부활", "raised")
    end },
    { "a fallen member its raiser can raise where it lies stays", function()
        local crew, lead = trio()
        lead.dead        = true
        bench.mob(crew, 1, 10, 2)
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "walked")
    end },
    { "a mob beside the body that has long stood idle still holds the raise, since it may only be blocked", function()
        local crew, lead = trio()
        lead.dead        = true
        bench.mob(crew, 1, 11, 10, { acted = crew.now - 3000 })
        bench.ready(crew)
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp), true, "doomed")
    end },
    { "a mob busy with a living member beside it does not hold the raise", function()
        local crew, lead, mend, more = trio()
        lead.dead                    = true
        more.x, more.y               = 12, 10
        bench.mob(crew, 1, 11, 10, { dealt = { more = 1 } })
        bench.ready(crew)
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp), false, "doomed")
    end },
    { "a mob far enough to arrive after the heals does not hold the raise", function()
        local crew, lead = trio()
        lead.dead        = true
        bench.mob(crew, 1, 10, 5)
        bench.ready(crew)
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp), false, "doomed")
        crew.members.mend.mp, crew.members.more.mp = 0, 0
        bench.equal(hands.doomed(crew, lead, 0), true, "doomed with no heal to follow")
    end },
    { "a ghost shut in for a whole round of blows is raised at the moment fewest land once the crew's heals outpace them", function()
        local crew, lead, mend = trio()
        for index, x in ipairs({ 9, 11 }) do
            bench.join(crew, "aid" .. index, "poet4", x, 13)
        end
        lead.dead = true
        for id, at in ipairs({ { 10, 9 }, { 9, 10 }, { 11, 10 }, { 10, 11 } }) do
            bench.mob(crew, id, at[1], at[2], { acted = crew.now - 1300, period = 1600 })
        end
        bench.ready(crew)
        local heal            = hands.mending(mend, crew.orders.mend)
        local cycle           = crew.mobs[1].period
        crew.orders.lead.blow = crew.orders.mend.steady.hp * 3.5
        local start           = crew.now
        local first           = nil
        while crew.now < start + cycle * 3 and first == nil do
            for _, mob in pairs(crew.mobs) do
                mob.acted = mob.acted + (crew.now - mob.acted) // mob.period * mob.period
            end
            first    = hands.doomed(crew, lead, heal, "mend") == false and crew.now or nil
            crew.now = crew.now + 10
        end
        assert(first ~= nil, "never raised")
        assert(first >= start + cycle, "raised before a round of blows was seen")
        assert((first + crew.margin - crew.mobs[1].acted) % cycle + crew.beat <= cycle, "raised with a blow due before the heals")
    end },
    { "a mob after a healer that is shut out beside the body counts against the raise, one that gets to the healer does not", function()
        local crew, lead, mend = trio()
        lead.dead              = true
        mend.x, mend.y         = 10, 12
        bench.mob(crew, 1, 10, 7)
        bench.ready(crew)
        local mob  = crew.mobs[1]
        local heal = crew.orders.mend.steady.hp
        mob.aims   = "mend"
        mob.acted  = crew.now - mob.period + 1
        hands.raised.mend = { lands = crew.beat, stands = mob.period * 4 }
        bench.equal(hands.dooms(crew, lead, heal, "mend"), 1, "it stops above the body, in line with the healer")
        mob.x = 11
        bench.equal(hands.dooms(crew, lead, heal, "mend") < 1, true, "it may slip past")
        mob.x = 12
        crew.taken = { [12 * crew.field.width + 9] = mob, [12 * crew.field.width + 11] = mob, [13 * crew.field.width + 10] = mob, [11 * crew.field.width + 10] = mob,
            [10 * crew.field.width + 12] = mob, [9 * crew.field.width + 11] = mob, [11 * crew.field.width + 11] = mob }
        bench.equal(hands.dooms(crew, lead, heal, "mend"), 0, "shut out away from the body")
        hands.raised.mend = nil
    end },
    { "a ghost shut in stays down while the heals in sight do not outpace the blows round it", function()
        local crew, lead, mend, more = trio()
        more.mp, more.dead           = 0, true
        lead.dead                    = true
        for id, at in ipairs({ { 10, 9 }, { 9, 10 }, { 11, 10 }, { 10, 11 } }) do
            bench.mob(crew, id, at[1], at[2], { acted = crew.now })
        end
        bench.ready(crew)
        crew.orders.lead.blow = crew.orders.mend.steady.hp * 4
        local heal            = hands.mending(mend, crew.orders.mend)
        for _ = 1, 300 do
            for _, mob in pairs(crew.mobs) do
                mob.acted = mob.acted + (crew.now - mob.acted) // mob.period * mob.period
            end
            bench.equal(hands.doomed(crew, lead, heal, "mend"), true, "doomed")
            crew.now = crew.now + 10
        end
    end },
    { "a fallen healer raises itself only when the mob beside its body will not strike before its heal", function()
        local crew, _, mend = trio()
        mend.dead           = true
        bench.mob(crew, 1, 10, 14, { acted = crew.now - 700 })
        bench.ready(crew)
        bench.equal(hands.rise(crew, mend, crew.orders.mend), nil, "beside a mob about to strike")
        crew.mobs[1].y = 18
        bench.ready(crew)
        bench.equal(hands.rise(crew, mend, crew.orders.mend).spell, "부활", "clear")
    end },
    { "a healer out of mana charges when no mob is beside it", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        mend.mp = 100
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "공력증강", "spell")
    end },
    { "a healer without the mana for a heal charges however little hp it has, since the charge leaves it its floor", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        bench.ready(crew)
        mend.mp, mend.hp = 100, crew.orders.mend.charge.floor + 1
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "공력증강", "spell")
    end },
    { "a healer charges earlier the more hp it has to pay with, and earlier still once its ratio skill is about ready", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        bench.ready(crew)
        local order  = crew.orders.mend
        local charge = order.charge
        local function bar(hp)
            for name in pairs(mend.spells) do
                mend.ready[name] = crew.now + 1000000
            end
            mend.hp = hp
            for percent = 100, 0, -1 do
                mend.mp = mend.max_mp * percent // 100
                bench.ready(crew)
                local action = hands.act(crew, mend, order)
                if action ~= nil and action.spell == charge.spell then
                    return percent
                end
            end
            return -1
        end
        local full, half = bar(mend.max_hp), bar(mend.max_hp * 70 // 100)
        assert(full > half and half > 0, "full " .. full .. " half " .. half)
        assert(full < 60, "a full bar left alone " .. full)
        mend.ready  = {}
        mend.hp     = mend.max_hp * 70 // 100
        local ready = -1
        for percent = 100, 0, -1 do
            mend.mp = mend.max_mp * percent // 100
            bench.ready(crew)
            local action = hands.act(crew, mend, order)
            if ready < 0 and action ~= nil and action.spell == charge.spell then
                ready = percent
            end
        end
        assert(ready > half, "ratio skill ready " .. ready .. " alone " .. half)
    end },
    { "a healer near death heals a hurt striker while the blow is beats away, and itself on the last beat before it", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "rogue4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 14)
        warded(crew, lead)
        warded(crew, mend)
        local mob = bench.mob(crew, 1, 10, 16, { damage = 500, period = 1500 })
        lead.hp = lead.max_hp // 2
        mend.hp = 100
        bench.ready(crew)
        mob.acted = crew.now
        bench.ready(crew)
        mend.peril, mend.verge, mend.due = math.huge, nil, nil
        local pick = hands.salve(crew, mend, crew.orders.mend)
        bench.equal(pick ~= nil and pick.target, "lead", "beats left before the blow: the striker")
        mob.x, mob.y, mob.acted = 10, 15, crew.now - mob.period + crew.beat // 2
        bench.ready(crew)
        mend.peril, mend.verge, mend.due = math.huge, nil, nil
        pick = hands.salve(crew, mend, crew.orders.mend)
        bench.equal(pick ~= nil and pick.target, "mend", "less than a beat left: itself")
    end },
    { "a healer one blow from death with a mob coming heals itself before a striker that has more time left", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 14)
        warded(crew, lead)
        warded(crew, mend)
        for oid, at in ipairs({ { 9, 10 }, { 11, 10 }, { 10, 9 }, { 10, 11 } }) do
            bench.mob(crew, oid, at[1], at[2], { dealt = { lead = 1 }, damage = 600000 })
        end
        bench.mob(crew, 5, 10, 16)
        lead.hp = lead.max_hp // 2
        mend.hp = 100
        bench.ready(crew)
        assert(lead.peril < crew.pace * crew.horizon, "the striker is in danger")
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.target, "mend", "heals itself first")
        crew.mobs[5] = nil
        bench.ready(crew)
        action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.target, "lead", "the striker first with nothing coming")
    end },
    { "a boss on the striker leaves a healer with health to spare healing the striker, and one on the healer does not", function()
        local function healed(aimed, hp)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            local mend = bench.join(crew, "mend", "poet4", 10, 14)
            warded(crew, lead)
            warded(crew, mend)
            bench.mob(crew, 1, 10, 9, { dealt = { lead = 1 } })
            bench.mob(crew, 2, 10, aimed == "lead" and 11 or 15, { dealt = { [aimed] = 1 }, aims = aimed, damage = 3000000 })
            lead.hp = lead.max_hp - 300000
            mend.hp = hp or mend.max_hp * 9 // 10
            bench.ready(crew)
            local action = hands.act(crew, mend, crew.orders.mend)
            return action ~= nil and action.target, crew.orders.mend.reserve
        end
        local target, far = healed("lead")
        bench.equal(target, "lead", "the striker holding the boss")
        local _, near = healed("mend")
        assert(far < near, "minimum with the boss on the striker " .. far .. " on the healer " .. near)
        assert(healed("mend", near - 1) ~= "lead", "saves itself when the boss beside it kills in one blow")
    end },
    { "a boss in sight that is on the striker changes nothing of how long a pressed healer stands", function()
        local function verge(boss)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            local mend = bench.join(crew, "mend", "poet4", 10, 16)
            warded(crew, lead)
            warded(crew, mend)
            bench.mob(crew, 1, 10, 17, { dealt = { mend = 1 }, damage = 300000 })
            if boss then
                bench.mob(crew, 2, 10, 9, { dealt = { lead = 1 }, damage = 3000000 })
            end
            mend.hp = 60000
            bench.ready(crew)
            return mend.verge
        end
        bench.equal(verge(true), verge(false), "how long it stands")
    end },
    { "a healer tops itself up for a coming mob less the farther it is, and never to what a mob beside it takes", function()
        local function owed(gap, hp)
            local crew = bench.crew(21, 30)
            bench.join(crew, "lead", "warrior4", 10, 4)
            local mend = bench.join(crew, "mend", "poet4", 10, 10)
            warded(crew, mend)
            bench.mob(crew, 1, 10, 10 + gap, { damage = 600000, acted = crew.now })
            mend.hp = hp or 100
            bench.ready(crew)
            return mend.owed ~= nil and mend.owed.short or 0, mend
        end
        local last = math.huge
        local shorts = {}
        for gap = 2, 8 do
            local short = owed(gap)
            shorts[#shorts + 1] = short
            assert(short <= last, "no more for a farther mob: " .. table.concat(shorts, " "))
            last = short
        end
        assert(shorts[1] > 0, "a mob two tiles off is owed for")
        bench.equal(shorts[#shorts], 0, "a far mob is ignored")
        local _, mend = owed(2)
        local crew    = bench.crew(21, 30)
        bench.join(crew, "lead", "warrior4", 10, 4)
        local beside = bench.join(crew, "mend", "poet4", 10, 10)
        warded(crew, beside)
        bench.mob(crew, 1, 10, 11, { damage = 600000, acted = crew.now })
        bench.ready(crew)
        local _, lowest = tactics.lasts(crew, beside, crew.orders.mend, beside.max_hp, beside.facing)
        assert(mend.owed.hp < beside.max_hp - lowest + 1, "less than a mob beside takes with no heals")
        local enough = owed(2, mend.owed.hp)
        bench.equal(enough, 0, "nothing owed once topped up")
    end },
    { "the mobs beside a striker are no threat to a healer standing off", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 14)
        for oid, at in ipairs({ { 9, 10 }, { 11, 10 }, { 10, 9 }, { 10, 11 } }) do
            bench.mob(crew, oid, at[1], at[2])
        end
        mend.hp = 100
        bench.ready(crew)
        bench.equal(tactics.lasts(crew, mend, crew.orders.mend, mend.hp, mend.facing, nil, true), math.huge, "no blow comes")
        bench.equal(mend.owed, nil, "nothing owed")
    end },
    { "a mob in front of a striker on the top row does not strike from behind", function()
        local function lowest(y)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior4", 10, y)
            lead.facing = 3
            bench.mob(crew, 1, 10, y + 1, { acted = crew.now })
            bench.ready(crew)
            local _, least = tactics.lasts(crew, lead, crew.orders.lead, lead.max_hp, lead.facing)
            return lead.max_hp - least
        end
        assert(lowest(5) > 0, "the mob in front lands blows")
        bench.equal(lowest(0), lowest(5), "the same blows on the top row")
    end },
    { "a healer out of mana beside a mob guards itself before it charges", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        bench.ready(crew)
        mend.mp, mend.hp = crew.orders.mend.guard.mp, mend.max_hp
        bench.mob(crew, 1, mend.x + 1, mend.y)
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, crew.orders.mend.guard.spell, "guard first")
        mend.buffs[crew.orders.mend.guard.spell] = crew.now + 12000
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "공력증강", "charge under the guard")
    end },
    { "a healer beside a mob without mana for its guard charges anyway", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        bench.ready(crew)
        mend.mp, mend.hp = crew.orders.mend.guard.mp - 1, mend.max_hp
        bench.mob(crew, 1, mend.x + 1, mend.y)
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "공력증강", "spell")
    end },
    { "a way out weighed on the mobs as they stand is not hit by the ones that would come", function()
        local breach = require("crew.breach")
        local function trial(still)
            local crew = bench.crew(40, 40)
            local lead = bench.join(crew, "lead", "warrior4", 20, 20)
            roaring(crew, lead)
            for id = 1, 8 do
                bench.mob(crew, id, 21 + id, 22, { damage = 100000, period = 250 })
            end
            bench.ready(crew)
            local goals = { crew.field.width * 20 + 30 }
            local trail = { goals = goals, still = still, steps = require("crew.field").airy(crew.field, goals) }
            return breach.trial(breach.scene(crew, lead, crew.orders.lead, trail), function() return 0 end, 60000), lead
        end
        local apart, lead = trial(true)
        bench.equal(apart.hp, lead.hp, "stands away from the path")
        bench.equal(trial(false).hp < lead.hp, true, "comes up to the path")
    end },
    { "a warrior resolved on a cone but walled in strikes its way to a tile that hits enough mobs, and holds its hp when no tile does", function()
        local function scene(crowd)
            local crew, lead = trio()
            crew.map = 1825
            lead.ready["포효검황"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
            lead.vow = { map = crew.map, spells = { ["극'백호참"] = crew.now }, leans = {} }
            local count = 0
            for _, tile in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                count = count + 1
                bench.mob(crew, count, lead.x + tile[1], lead.y + tile[2], { damage = 100, hp = 1000000, max_hp = 1000000 })
            end
            for _, tile in ipairs(crowd) do
                count = count + 1
                bench.mob(crew, count, tile[1], tile[2], { damage = 100 })
            end
            bench.ready(crew)
            lead.hp = lead.max_hp * 3 // 4
            return crew, lead, hands.cleave(crew, lead, crew.orders.lead)
        end
        local crowd = {}
        for y = 2, 5 do
            for x = 7, 13 do
                crowd[#crowd + 1] = { x, y }
            end
        end
        local crew, lead, prey = scene(crowd)
        bench.equal(crew.mobs[prey] ~= nil and prey <= 4, true, "one of those around it")
        bench.equal((hands.act(crew, lead, crew.orders.lead) or {}).oid, prey, "is struck")
        local _, _, none = scene({ { 1, 1 }, { 1, 19 }, { 19, 1 }, { 19, 19 } })
        bench.equal(none, nil, "no tile strikes enough of them")
    end },
    { "a warrior resolves on a cone when twice its tiles in mobs are on screen, holds its hp strikes while short of hp and fires it at full hp on the face that strikes most", function()
        local crew, lead = trio()
        crew.map = 1825
        lead.ready["포효검황"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
        for id, tile in ipairs({ { 13, 8 }, { 13, 9 }, { 13, 10 }, { 13, 11 }, { 13, 12 }, { 12, 9 }, { 12, 11 }, { 12, 10 }, { 14, 8 }, { 14, 9 }, { 14, 10 }, { 14, 11 }, { 14, 12 }, { 15, 10 }, { 4, 4 }, { 4, 16 }, { 6, 4 }, { 6, 16 } }) do
            bench.mob(crew, id, tile[1], tile[2], { damage = 100 })
        end
        bench.ready(crew)
        bench.equal(crew.blast, nil, "a cone is no blast plan")
        lead.hp = lead.max_hp // 2
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(lead.vow.spells["극'백호참"] ~= nil, true, "resolved")
        bench.equal(action ~= nil and (action.spell == "극'백호참" or action.spell == crew.orders.lead.strike.spell), false, "no hp spent while the hp refills")
        lead.hp = lead.max_hp
        action  = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell, "극'백호참", "cast at full hp")
        bench.equal(action.face, 2, "faces them")
        bench.equal(action.count, 8, "hits")
    end },
    { "a warrior that already fells every mob of the crowd with one cone does not wait for more hp", function()
        local crew, lead = trio()
        crew.map = 1825
        lead.ready["포효검황"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
        for id, tile in ipairs({ { 13, 8 }, { 13, 9 }, { 13, 10 }, { 13, 11 }, { 13, 12 }, { 12, 9 }, { 12, 11 }, { 12, 10 }, { 14, 8 }, { 14, 9 }, { 14, 10 }, { 14, 11 }, { 14, 12 }, { 15, 10 }, { 4, 4 }, { 4, 16 }, { 6, 4 }, { 6, 16 } }) do
            bench.mob(crew, id, tile[1], tile[2], { damage = 100, hp = 100000 })
        end
        lead.ready["극'백호참"] = crew.now
        bench.ready(crew)
        lead.hp = lead.max_hp // 2
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell, "극'백호참", "half the hp already fells them all")
        bench.equal(action.count, 8, "hits")
    end },
    { "a cone is resolved once the mobs on screen pass its tiles, sooner the more they pass, given up when they fall short, and its bar falls from eight tiles to six over its cooldown", function()
        local crew, lead = trio()
        crew.map = 1825
        lead.ready["포효검황"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
        lead.ready["극'백호참"] = crew.now - 60000
        for id = 1, 14 do
            bench.mob(crew, id, 10 + (id - 1) % 7 - 3, 3 + (id - 1) // 7, { damage = 100 })
        end
        bench.ready(crew)
        hands.act(crew, lead, crew.orders.lead)
        bench.equal(lead.vow.spells["극'백호참"], nil, "five over nine is not enough at once")
        local delay = 0
        for _, sweep in ipairs(crew.orders.lead.sweeps) do
            delay = sweep.spell == "극'백호참" and sweep.delay or delay
        end
        crew.now = crew.now + delay * 0.5
        bench.ready(crew)
        hands.act(crew, lead, crew.orders.lead)
        bench.equal(lead.vow.spells["극'백호참"], nil, "nor after half the cooldown")
        crew.now = crew.now + delay * 0.35
        bench.ready(crew)
        hands.act(crew, lead, crew.orders.lead)
        bench.equal(lead.vow.spells["극'백호참"] ~= nil, true, "the time spent with them adds up")
        for id = 7, 14 do
            crew.mobs[id] = nil
        end
        bench.ready(crew)
        hands.act(crew, lead, crew.orders.lead)
        bench.equal(lead.vow.spells["극'백호참"], nil, "given up once fewer than its tiles are left")
        lead.vow = nil
        crew.mobs = {}
        for id = 1, 18 do
            bench.mob(crew, id, 10 + (id - 1) % 9 - 4, 3 + (id - 1) // 9, { damage = 100 })
        end
        bench.ready(crew)
        hands.act(crew, lead, crew.orders.lead)
        bench.equal(lead.vow.spells["극'백호참"] ~= nil, true, "twice its tiles resolve at once")
        lead.vow = nil
        crew.mobs = {}
        for id, tile in ipairs({ { 13, 9 }, { 13, 10 }, { 13, 11 }, { 12, 10 }, { 11, 10 }, { 12, 9 }, { 12, 11 }, { 11, 9 }, { 11, 11 }, { 9, 9 }, { 9, 11 }, { 8, 10 }, { 10, 8 }, { 10, 12 }, { 4, 4 }, { 16, 4 }, { 4, 16 }, { 16, 16 } }) do
            bench.mob(crew, id, tile[1], tile[2], { damage = 100 })
        end
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell, "극'백호참", "seven of nine clears the bar of six once the cooldown is spent")
        lead.vow, lead.ready["극'백호참"] = nil, crew.now
        bench.ready(crew)
        action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell == "극'백호참", false, "seven of nine is short of the bar when just ready")
    end },
    { "a warrior that waits for a cone short of its mana drinks for it, and with no bottle gives the cone up once the strikes held back outweigh it", function()
        local crew, lead = trio()
        crew.map = 1825
        lead.ready["포효검황"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
        for id, tile in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 9 }, { 10, 11 }, { 4, 4 }, { 5, 4 }, { 6, 4 }, { 7, 4 }, { 4, 16 }, { 5, 16 }, { 6, 16 }, { 7, 16 }, { 13, 4 }, { 14, 4 }, { 15, 4 }, { 13, 16 }, { 14, 16 }, { 15, 16 } }) do
            bench.mob(crew, id, tile[1], tile[2], { damage = 1 })
        end
        lead.mp, lead.stock = 0, { ["동동주"] = 10 }
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(lead.vow.spells["극'백호참"] ~= nil, true, "resolved")
        bench.equal(action ~= nil and action.item, "동동주", "drinks for the cone")
        lead.stock = {}
        local held = true
        for _ = 1, math.ceil(50000 / crew.beat) do
            crew.now = crew.now + crew.beat
            bench.ready(crew)
            hands.act(crew, lead, crew.orders.lead)
            held = held and lead.vow.spells["극'백호참"] ~= nil
        end
        bench.equal(held, false, "gives it up with nothing to drink")
    end },
    { "a warrior that waits at full hp for a cone whose face never forms gives it up once the strikes held back outweigh it, and gathers for it anew", function()
        local crew, lead = trio()
        crew.map = 1825
        lead.ready["포효검황"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
        for id, tile in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 9 }, { 10, 11 }, { 4, 4 }, { 5, 4 }, { 6, 4 }, { 7, 4 }, { 4, 16 }, { 5, 16 }, { 6, 16 }, { 7, 16 }, { 13, 4 }, { 14, 4 }, { 15, 4 }, { 13, 16 }, { 14, 16 }, { 15, 16 } }) do
            bench.mob(crew, id, tile[1], tile[2], { damage = 1 })
        end
        bench.ready(crew)
        local function struck(span)
            local count = 0
            for _ = 1, math.ceil(span / crew.beat) do
                crew.now     = crew.now + crew.beat
                lead.hp      = lead.max_hp
                lead.mp      = lead.max_mp
                lead.casting = crew.now
                bench.ready(crew)
                local action = hands.act(crew, lead, crew.orders.lead)
                count        = count + ((action ~= nil and action.spell == crew.orders.lead.strike.spell) and 1 or 0)
            end
            return count
        end
        bench.equal(struck(2000), 0, "holds its strikes at first")
        bench.equal(struck(50000) > 0, true, "strikes again before the cooldown would have passed")
        bench.equal(lead.vow.spells["극'백호참"], nil, "the cone is given up")
    end },
    { "the all-in strike is cast only on a mob the half strike leaves alive, with no other blow due before the heals lift the bar", function()
        local crew, lead = trio()
        local prey = bench.mob(crew, 1, 11, 10, { damage = 1000 })
        lead.spells["동귀어진"] = true
        bench.ready(crew)
        prey.hp = lead.hp + 1
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "동귀어진", "ends it")
        prey.hp = lead.hp
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "백호참", "the half strike ends it")
        prey.hp = lead.hp * 2 + 1
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "백호참", "would live through it")
        prey.hp = lead.hp + 1
        local other = bench.mob(crew, 2, 10, 9, { damage = 1000, acted = crew.now - 100 })
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "동귀어진", "another mob beside me with room to step away")
        other.acted = crew.now - 750
        bench.ready(crew)
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell ~= "동귀어진", true, "its blow lands before the step away can")
    end },
    { "the all-in strike waits while a far mob may shoot before the first heal, and goes while its shot is known to cool", function()
        local crew, lead = trio()
        local prey = bench.mob(crew, 1, 11, 10, { damage = 1000 })
        local far  = bench.mob(crew, 2, 10, 5, { damage = 1000, id = 1143, acted = crew.now - 700 })
        far.aims   = "lead"
        lead.spells["동귀어진"] = true
        prey.hp    = lead.hp + 1
        local function ends(chants)
            far.chants = chants
            bench.ready(crew)
            prey.hp = lead.hp + 1
            return hands.act(crew, lead, crew.orders.lead).spell == "동귀어진"
        end
        bench.equal(ends(nil), false, "never seen to shoot")
        bench.equal(ends({ [147] = { at = crew.now - 500 } }), true, "it shot a moment ago")
        bench.equal(ends({ [147] = { at = crew.now - 3990 } }), false, "it can shoot again before the heal")
        bench.equal(ends({ [147] = { at = crew.now - 500, before = crew.now - 2000 } }), false, "two shots too close, one of them another mob's")
    end },
    { "the all-in strike is weighed by the mob's defence, its curse and the aura on the striker", function()
        local crew, lead = trio()
        local prey = bench.mob(crew, 1, 11, 10, { damage = 1000, defense = -70 })
        lead.spells["동귀어진"] = true
        crew.curse = 50
        bench.ready(crew)
        crew.curse = 50
        prey.hp = math.floor(lead.hp * 1.5)
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell ~= "동귀어진", true, "an uncursed mob would live through it")
        prey.cursed = true
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "동귀어진", "a cursed one falls")
        prey.cursed = false
        lead.buffs["파력무참진"] = crew.now + 10000
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "동귀어진", "an uncursed one falls under the aura")
        prey.hp = math.floor(lead.hp * 2.05)
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell ~= "동귀어진", true, "a tougher one lives through the aura alone")
        lead.buffs["진백호령"] = crew.now + 10000
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell, "동귀어진", "it falls with the surge on top")
    end },
    { "a strike is weighed with every skill buff on the striker, and without those that ran out", function()
        local crew, lead = trio()
        local prey = bench.mob(crew, 1, 11, 10, { damage = 1000, hp = 100000000, max_hp = 100000000 })
        bench.ready(crew)
        local strike = crew.orders.lead.strike
        local bare = tactics.struck(crew, lead, strike, prey)
        lead.buffs["파력무참진"] = crew.now + 10000
        bench.equal(tactics.struck(crew, lead, strike, prey), bare * 2, "under the aura")
        lead.buffs["진백호령"] = crew.now + 10000
        bench.equal(tactics.struck(crew, lead, strike, prey), bare * 5 / 2, "with the surge on top")
        lead.buffs["파력무참진"] = crew.now
        bench.equal(tactics.struck(crew, lead, strike, prey), bare * 3 / 2, "the aura gone")
    end },
    { "a healer under its invincible guard heals the hurt striker, not itself", function()
        local crew, lead, mend = trio()
        bench.mob(crew, 1, 9, 13, { damage = 1000 })
        bench.mob(crew, 2, 11, 13, { damage = 1000 })
        bench.mob(crew, 3, 10, 14, { damage = 1000 })
        bench.mob(crew, 4, 10, 9, { damage = 1000 })
        lead.hp = 3000
        mend.max_hp, mend.hp = 5801, 5800
        mend.spells = { ["봉황의기원"] = true, ["금강불체"] = true }
        bench.ready(crew)
        local bare = hands.act(crew, mend, crew.orders.mend)
        bench.equal(bare ~= nil and (bare.target == "mend" or bare.spell == "금강불체"), true, "unguarded it looks to itself")
        mend.buffs["금강불체"] = crew.now + 12000
        bench.ready(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell == "봉황의기원" and action.target or nil, "lead", "the striker")
    end },
    { "a member heals itself only when the health it gains outweighs the share of its mana and drinks the cast takes", function()
        local crew = bench.crew()
        local lone = bench.join(crew, "lone", "warrior35", 10, 10, { swing = 300 })
        lone.spells = { ["대지의기원"] = true }
        lone.max_hp, lone.hp = 620, 300
        lone.max_mp, lone.mp = 226, 226
        bench.ready(crew)
        local action = hands.act(crew, lone, crew.orders.lone)
        bench.equal(action ~= nil and action.spell or nil, nil, "the cast takes more of its mana than it gives health")
        lone.stock["홍주"] = 5
        bench.ready(crew)
        action = hands.act(crew, lone, crew.orders.lone)
        bench.equal(action ~= nil and action.spell, "대지의기원", "drinks in the pack make the mana cheap enough")
        lone.max_hp = 1640808
        bench.ready(crew)
        action = hands.act(crew, lone, crew.orders.lone)
        bench.equal(action ~= nil and action.spell or nil, nil, "the same heal is nothing against a large health bar")
        local crew, lead, mend = trio()
        lead.spells = { ["대지의기원"] = true, ["백호참"] = true }
        lead.hp = lead.max_hp // 10
        lead.stock["홍주"] = 5
        bench.ready(crew)
        action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell == "대지의기원", false, "a healer beside it gives far more than its own heal")
    end },
    { "a healer at full health is not its own heal target", function()
        local crew, lead, mend = trio()
        bench.mob(crew, 1, 9, 13, { damage = 1000 })
        bench.mob(crew, 2, 11, 13, { damage = 1000 })
        bench.mob(crew, 3, 10, 14, { damage = 1000 })
        mend.max_hp, mend.hp = 5801, 5801
        mend.spells = { ["봉황의기원"] = true }
        bench.ready(crew)
        local action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.target == "mend", false, "no heal on a full bar")
    end },
    { "mana from a drink goes only to the charge", function()
        local crew, lead, mend = trio()
        lead.hp = lead.max_hp // 2
        mend.spells = { ["생명의기원"] = true, ["공력증강"] = true }
        mend.max_mp, mend.mp = 8696, 0
        mend.stock["홍주"] = 5
        bench.ready(crew)
        local order = crew.orders.mend
        bench.equal(hands.act(crew, mend, order).kind, "drink", "drinks with no mana")
        mend.mp = 300
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, order).spell, order.charge.spell, "the charge comes next")
        mend.mp = 270
        bench.equal(hands.act(crew, mend, order).spell, order.charge.spell, "again after a failed charge")
        mend.mp = mend.max_mp
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, order).spell ~= order.charge.spell, true, "charged: back to healing")
    end },
    { "the all-in strike with another blow due before the heals is held when no step gets away from it", function()
        local crew = bench.crew(21, 21, { { 9, 10 }, { 10, 11 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.join(crew, "more", "poet4", 12, 13)
        local prey = bench.mob(crew, 1, 11, 10, { damage = 1000 })
        lead.spells["동귀어진"] = true
        bench.mob(crew, 2, 10, 9, { damage = 1000, acted = crew.now - 750 })
        bench.ready(crew)
        prey.hp = lead.hp + 1
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell ~= "동귀어진", true, "cornered")
    end },
    {
        "a striker with a healer keeps the larger of the blows of every mob beside it over the window and its brace after its hp strike, counting the heals of a healer that can pay for them only after a delay, and every blow before the first heal critical when it has nowhere to step", function()
        local function strikes(share, ring, mp)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior63", 10, 10, { defense = -40 })
            bench.join(crew, "mend", "poet63", 12, 12, { mp = mp })
            local spots = { { 11, 10 }, { 10, 11 }, { 10, 9 }, { 9, 10 } }
            for index = 1, ring do
                bench.mob(crew, index, spots[index][1], spots[index][2], { damage = 110, period = 1100, hp = 17000, max_hp = 17000 })
            end
            lead.hp = lead.max_hp * share // 100
            bench.ready(crew)
            lead.swung   = crew.now + 1000
            local order  = crew.orders.lead
            return hands.affords(crew, lead, order, math.floor(lead.hp * order.strike.cost), 2)
        end
        bench.equal(strikes(100, 4, 2154), true, "full hp beside four")
        bench.equal(strikes(100, 4, 0), true, "full hp beside four with a dry healer")
        bench.equal(strikes(30, 1, 2154), true, "low hp beside one")
        bench.equal(strikes(30, 3, 2154), true, "the same hp beside three, the fourth side open to step away")
        bench.equal(strikes(30, 4, 2154), false, "the same hp beside four, nowhere to step: every blow before the first heal is critical")
        bench.equal(strikes(50, 4, 2154), true, "half hp beside four outlasts critical blows until the first heal")
        bench.equal(strikes(45, 4, 2154), false, "a little less does not")
        bench.equal(strikes(50, 4, 0), true, "half hp beside four with a dry healer that charges first")
        bench.equal(strikes(45, 4, 0), false, "a little less with a dry healer")
    end },
    { "a striker low on hp holds its strike for the heals it can wait for, but not while a big heal would spill or the blow kills", function()
        local function strikes(share, life, ready, mana)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior63", 10, 10, { defense = -40 })
            local mend = bench.join(crew, "mend", "poet63", 12, 12, { mp = 2154 })
            for index, spot in ipairs({ { 11, 10 }, { 10, 11 }, { 10, 9 } }) do
                bench.mob(crew, index, spot[1], spot[2], { damage = 110, period = 1100, hp = life, max_hp = 17000 })
            end
            if ready ~= nil then
                mend.spells["백호의희원"] = true
                mend.ready["백호의희원"]  = ready and 0 or crew.now + 60000
            end
            lead.hp = lead.max_hp * share // 100
            bench.ready(crew)
            lead.swung = crew.now + 1000
            if mana ~= nil then
                lead.mp, lead.stock = mana, { ["홍주"] = 10 }
                bench.ready(crew)
            end
            local action = hands.act(crew, lead, crew.orders.lead)
            return action ~= nil and action.spell == "건곤대나이", crew.orders.mend.burst ~= nil, action ~= nil and action.item or nil
        end
        bench.equal(strikes(30, 17000), false, "waits for the heals")
        bench.equal(strikes(90, 17000), true, "no room left to fill")
        bench.equal(strikes(30, 100), true, "the blow kills")
        local struck, known = strikes(30, 17000, true)
        bench.equal(known, true, "the healer plans the big heal")
        bench.equal(struck, true, "the big heal would spill")
        bench.equal(strikes(30, 17000, false), false, "the big heal is far off")
        bench.equal(select(3, strikes(30, 17000, nil, 0)), "홍주", "drinks while it waits")
    end },
    { "a striker with a side open counts every blow before the first heal critical for its hp strike once the blows come before it could step away", function()
        local function strikes(share)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior63", 10, 10, { defense = -40 })
            bench.join(crew, "mend", "poet63", 12, 12, { mp = 2154 })
            local spots = { { 11, 10 }, { 10, 11 }, { 10, 9 } }
            for index = 1, #spots do
                bench.mob(crew, index, spots[index][1], spots[index][2], { damage = 110, period = 1100, hp = 17000, max_hp = 17000, acted = crew.now - 1000 })
            end
            lead.hp = lead.max_hp * share // 100
            bench.ready(crew)
            lead.swung   = crew.now + 1000
            local action = hands.act(crew, lead, crew.orders.lead)
            return action ~= nil and action.spell == "건곤대나이"
        end
        bench.equal(strikes(40), false, "the blows by their odds leave room, the critical ones do not")
        bench.equal(strikes(60), true, "enough hp for critical blows until the first heal")
    end },
    { "the group heal is cast by one healer when the striker and another member are hurt", function()
        local crew, lead, mend, more = trio()
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        mend.spells["백호의희원'첨"] = true
        more.spells["백호의희원'첨"] = true
        bench.mob(crew, 1, 14, 10)
        crew.mobs[1].cursed = true
        bench.ready(crew)
        lead.hp = lead.max_hp // 2
        bench.ready(crew)
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell ~= "백호의희원'첨", true, "only the striker is hurt")
        more.hp = more.max_hp // 2
        mend.mp = (lead.max_hp - lead.hp) * 2 // 3
        more.mp = mend.mp
        bench.ready(crew)
        crew.orders.mend.charge, crew.orders.more.charge = nil, nil
        bench.equal(hands.act(crew, mend, crew.orders.mend).spell, "백호의희원'첨", "two are hurt")
        bench.equal(hands.act(crew, more, crew.orders.more).spell ~= "백호의희원'첨", true, "one healer casts it")
    end },
    { "a healer that charges gives the big heal at full mana once the striker misses most of it, never for a scratch", function()
        local crew, lead, mend, more = trio()
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 14, 10)
        crew.mobs[1].cursed = true
        local function chosen(hp)
            lead.hp      = hp
            mend.casting = nil
            bench.ready(crew)
            local action = hands.act(crew, mend, crew.orders.mend)
            return action ~= nil and action.spell or nil
        end
        assert(mend.max_mp * 3 // 2 > lead.max_hp, "a full heal always spills")
        bench.equal(chosen(lead.max_hp // 10), "백호의희원", "most of it lands")
        bench.equal(chosen(lead.max_hp * 9 // 10), "봉황의기원", "most of it would spill")
    end },
    { "the turn for the big heal passes to a healer whose heal pays", function()
        local crew, lead, mend, more = trio()
        bench.ready(crew)
        lead.hp = lead.max_hp - 6 * crew.orders.mend.steady.hp
        mend.mp = mend.max_mp
        more.mp = (lead.max_hp - lead.hp) * 2 // 3
        bench.ready(crew)
        bench.equal(crew.burst, "more", "the first in line would spill most of it")
    end },
    { "the group heal cools by the mates it reaches", function()
        local crew, _, mend = trio()
        bench.ready(crew)
        local mates, body = tactics.flock(crew, mend)
        local delay       = require("crew.data.spells").spells["백호의희원'첨"].delay
        bench.equal(#mates, 2, "two mates in sight")
        bench.equal(delay(body), delay(setmetatable({ crew = 2 }, { __index = mend })), "counted")
        assert(delay(body) < delay(mend), "shorter than for one alone")
    end },
    { "a rogue with a mob beside it and no cloak cloaks before it swings", function()
        local crew  = bench.crew()
        local rogue = bench.join(crew, "rogue", "rogue99", 10, 10, { swing = 500, mp = 0 })
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 100 })
        bench.ready(crew)
        local action = hands.act(crew, rogue, crew.orders.rogue)
        bench.equal(action ~= nil and action.spell, "투명", "cloak first")
    end },
    { "a cloaked rogue whose swing is cooling vaults over the mob it faces", function()
        local crew  = bench.crew()
        local rogue = bench.join(crew, "rogue", "rogue99", 10, 10, { swing = 500, mp = 0 })
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 100 })
        rogue.buffs["투명"] = crew.now + 100000
        rogue.swung = crew.now + 400
        bench.ready(crew)
        local action = hands.act(crew, rogue, crew.orders.rogue)
        bench.equal(action ~= nil and action.spell, "비영승보", "vault")
    end },
    { "a rogue strikes from full hp and cloaks while the heals have its spent hp to climb back", function()
        local crew  = bench.crew()
        local rogue = bench.join(crew, "rogue", "rogue63", 10, 10, { swing = 400, stock = { ["동동주"] = 50 } })
        bench.join(crew, "mend", "poet63", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 100, hp = 200000, max_hp = 200000 })
        bench.ready(crew)
        local full = hands.act(crew, rogue, crew.orders.rogue)
        bench.equal(full ~= nil and full.spell, "필살검무", "full hp: strike")
        rogue.hp = rogue.max_hp // 2
        bench.ready(crew)
        local low = hands.act(crew, rogue, crew.orders.rogue)
        bench.equal(low ~= nil and low.spell, "투명", "half hp: cloak")
    end },
    { "a warrior strikes whatever hp it has left over its heals", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior63", 10, 10, { swing = 400 })
        bench.join(crew, "mend", "poet63", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 100, hp = 200000, max_hp = 200000 })
        lead.hp = lead.max_hp * 2 // 3
        bench.ready(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.kind, "cast", "strike")
        bench.equal(action.spell, crew.orders.lead.strike.spell, "its strike")
    end },
    { "a rogue seizes the pile one step off instead of stepping onto it", function()
        local crew  = bench.crew()
        local rogue = bench.join(crew, "rogue", "rogue99", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 13)
        rogue.piles = { { oid = 50, x = 11, y = 10, names = { "도토리" }, price = 100 } }
        rogue.buffs["삼중공격"] = crew.now + 100000
        rogue.buffs["분신"] = crew.now + 100000
        bench.ready(crew)
        local action = hands.run(crew, rogue, crew.orders.rogue)
        bench.equal(action ~= nil and action.spell, "노획", "seize")
        bench.equal(action.face, field.toward(10, 10, 11, 10), "faces the pile")
        bench.ready(crew)
        local again = hands.run(crew, rogue, crew.orders.rogue)
        bench.equal(again ~= nil and again.spell == "노획", false, "a pile is seized once")
    end },
    { "a rogue whose strike is cooling strikes with a spare one", function()
        local crew  = bench.crew()
        local rogue = bench.join(crew, "rogue", "rogue4", 10, 10, { swing = 500 })
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 100 })
        rogue.ready["백호검무"] = crew.now + 10000
        rogue.ready["분혼경천"] = crew.now + 10000
        rogue.buffs["삼중공격"] = crew.now + 100000
        rogue.buffs["분신"] = crew.now + 100000
        bench.ready(crew)
        local action = hands.act(crew, rogue, crew.orders.rogue)
        bench.equal(action ~= nil and action.spell, "무형검", "spare")
    end },
    { "a rogue strikes with the strike that deals the most through the mob's defense and its own mark, the cheaper one on a tie", function()
        local function pick(change, cooling, marks)
            local crew  = bench.crew()
            local rogue = bench.join(crew, "rogue", "rogue4", 10, 10, { swing = 500 })
            bench.join(crew, "mend", "poet4", 10, 13)
            local mob = bench.mob(crew, 1, 10, 9, change)
            mob.marks = marks
            rogue.ready["분혼경천"] = crew.now + 10000
            rogue.buffs["삼중공격"] = crew.now + 100000
            rogue.buffs["분신"] = crew.now + 100000
            for _, spell in ipairs(cooling or {}) do
                rogue.ready[spell] = crew.now + 10000
            end
            bench.ready(crew)
            if marks ~= nil then
                for spell in pairs(marks) do
                    marks[spell] = crew.now + 1000
                end
            end
            local hp, mp = rogue.hp, rogue.mp
            local action = hands.act(crew, rogue, crew.orders.rogue)
            return action ~= nil and action.spell, { hp = hp, mp = mp }
        end
        local _, rogue = pick({ damage = 100 })
        local bare     = tactics.soak(rogue.hp + math.min(20000, rogue.mp), -60)
        local marked   = tactics.soak(rogue.hp + math.min(20000, rogue.mp), -30)
        assert(bare < marked, "the mark outweighs the bare strike")
        bench.equal(pick({ damage = 100, hp = 20000000, max_hp = 20000000, defense = -90 }), "무형검", "a mob no strike kills takes the heaviest mark")
        bench.equal(pick({ damage = 100, hp = 10, max_hp = 10, defense = -90 }), "백호검무", "a mob any strike kills takes the cheapest")
        bench.equal(pick({ damage = 100, hp = bare + 1, max_hp = bare + 1, defense = -60 }, { "무형검" }), "이기어검", "a mob only the marked strike kills")
        bench.equal(pick({ damage = 100, hp = bare + 1, max_hp = bare + 1, defense = -60 }, { "무형검" }, { ["무형검"] = 0 }), "백호검무",
            "a crewmate's live mark lets the cheapest strike kill")
    end },
    { "a rogue casts its copies right before a strike that leaves hunted hp standing, and strikes at once otherwise", function()
        local function first(change, setup)
            local crew  = bench.crew()
            local rogue = bench.join(crew, "rogue", "rogue4", 10, 10, { swing = 500 })
            bench.join(crew, "mend", "poet4", 10, 13)
            rogue.spells["지옥무영"] = true
            bench.mob(crew, 1, 10, 9, change)
            rogue.ready["분혼경천"] = crew.now + 10000
            rogue.ready["무형검"] = crew.now + 10000
            rogue.ready["이기어검"] = crew.now + 10000
            rogue.buffs["삼중공격"] = crew.now + 100000
            rogue.buffs["분신"] = crew.now + 100000
            if setup ~= nil then
                setup(crew, rogue)
            end
            bench.ready(crew)
            local action = hands.act(crew, rogue, crew.orders.rogue)
            return action ~= nil and action.spell or nil
        end
        bench.equal(first({ damage = 100, hp = 20000000, max_hp = 20000000 }), "지옥무영", "a mob one strike leaves standing")
        bench.equal(first({ damage = 100, hp = 10, max_hp = 10 }), "백호검무", "a mob one strike kills")
        bench.equal(first({ damage = 100, hp = 10, max_hp = 10 }, function(crew)
            bench.mob(crew, 2, 14, 10, { damage = 100, hp = 20000000, max_hp = 20000000 })
        end), "지옥무영", "a second hunted mob still to kill")
        bench.equal(first({ damage = 100, hp = 20000000, max_hp = 20000000 }, function(crew, rogue)
            rogue.buffs["지옥무영"] = crew.now + 30000
        end), "백호검무", "copies already out")
        bench.equal(first({ damage = 100, hp = 20000000, max_hp = 20000000 }, function(crew, rogue)
            rogue.mp = 400
        end), "백호검무", "no mana for the copies and the strike")
        bench.equal(first({ damage = 100, hp = 20000000, max_hp = 20000000 }, function(crew, rogue)
            rogue.ready["지옥무영"] = crew.now + 10000
        end), "백호검무", "copies cooling")
        bench.equal(first({ damage = 100, hp = 20000000, max_hp = 20000000 }, function(crew)
            for dx = -1, 1 do
                for dy = -1, 1 do
                    if (dx ~= 0 or dy ~= -1) and (dx ~= 0 or dy ~= 0) then
                        crew.field.open[(10 + dy) * crew.field.width + 10 + dx] = false
                    end
                end
            end
        end), "백호검무", "no free tile beside for a copy")
    end },
    { "nobody pours mana into a rogue whose strike drains it", function()
        local crew = bench.crew()
        bench.join(crew, "rogue", "rogue63", 10, 10, { mp = 0 })
        local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 1 } })
        bench.ready(crew)
        bench.equal(hands.pour(crew, mend, crew.orders.mend), nil, "no pour")
        bench.equal(crew.orders.rogue.strike.spell, "필살검무", "strike")
    end },
    { "a healer pours its mana away only when the lead stands through the beats its heals then miss", function()
        local function pours(hp, mobs)
            local crew = bench.crew(21, 21)
            local lead = bench.join(crew, "lead", "warrior4", 10, 10, { mp = 0 })
            local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 3 } })
            lead.hp    = math.floor(lead.max_hp * hp)
            for index = 1, mobs do
                bench.mob(crew, index, 10 + ({ 1, -1, 0 })[index], 10 + ({ 0, 0, -1 })[index], { damage = lead.max_hp // 5, hp = 20000000, max_hp = 20000000 })
            end
            bench.ready(crew)
            return hands.pour(crew, mend, crew.orders.mend) ~= nil
        end
        bench.equal(pours(1, 0), true, "a calm lead")
        bench.equal(pours(0.9, 1), true, "one mob the lead outlasts")
        bench.equal(pours(0.9, 2), false, "two mobs that fell the lead before the heals return")
    end },
    { "of two healers about to charge only the one with more mana pours, and none while a pour is under way", function()
        local crew = bench.crew(21, 21)
        bench.join(crew, "lead", "warrior4", 10, 10, { mp = 0 })
        local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 3 } })
        local more = bench.join(crew, "more", "poet4", 12, 13, { stock = { ["동동주"] = 3 } })
        mend.mp, more.mp = 200, 100
        bench.ready(crew)
        bench.equal(hands.pour(crew, more, crew.orders.more), nil, "the one with less to give")
        bench.equal(hands.pour(crew, mend, crew.orders.mend) ~= nil, true, "the one with more")
        bench.equal(mend.pouring, true, "marked")
        more.mp = 300
        bench.equal(hands.pour(crew, more, crew.orders.more), nil, "none over a pour under way")
    end },
    { "a healer pours at any mana into a lead with nothing to fuel its strike, and into one that can drink only when it is about to charge", function()
        local function first(share, change, setup)
            local crew = bench.crew(21, 21)
            local lead = bench.join(crew, "lead", "warrior4", 10, 10, { mp = 16 })
            local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 5 } })
            mend.mp    = math.floor(mend.max_mp * share)
            for key, value in pairs(change or {}) do
                lead[key] = value
            end
            for index, at in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 9 }, { 15, 5 } }) do
                bench.mob(crew, index, at[1], at[2], { damage = 100, hp = 20000000, max_hp = 20000000, cursed = true })
            end
            bench.ready(crew)
            for _, boon in ipairs(crew.orders.mend.boons or {}) do
                lead.buffs[boon.spell], mend.buffs[boon.spell] = crew.now + 1000000, crew.now + 1000000
            end
            if setup ~= nil then
                setup(crew, lead, mend)
            end
            tactics.review(crew)
            local action = hands.act(crew, mend, crew.orders.mend)
            return action ~= nil and action.spell == "공력주입" and action.target == "lead"
        end
        for _, share in ipairs({ 1, 0.97, 0.6, 0.2 }) do
            bench.equal(first(share), true, "nothing to drink, healer at " .. share)
            bench.equal(first(share, { stock = { ["동동주"] = 5 } }), share < 0.9, "동동주, healer at " .. share)
            bench.equal(first(share, { stock = { ["팔과탕"] = 5 } }), share < 0.9, "팔과탕, healer at " .. share)
            bench.equal(first(share, { dry = false }), share < 0.9, "drinks known only as not dry, healer at " .. share)
            bench.equal(first(share, { mp = 60 }), share < 0.9, "mana for a strike left, healer at " .. share)
            bench.equal(first(share, nil, function(_, _, mend)
                mend.stock = {}
            end), false, "a healer with no drink at " .. share)
        end
        bench.equal(first(1, nil, function(_, lead)
            lead.hp = 100
        end), false, "a lead near death")
    end },
    { "a warrior out of mana that waits for its cone gets the mana from a full healer and fires the cone with it", function()
        local crew = bench.crew(21, 21)
        crew.map   = 1825
        local lead = bench.join(crew, "lead", "warrior4", 10, 10, { mp = 0 })
        local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 5 } })
        lead.ready["포효검황"], lead.ready["어검술"] = crew.now + 1000000, crew.now + 1000000
        for id, tile in ipairs({ { 13, 8 }, { 13, 9 }, { 13, 10 }, { 13, 11 }, { 13, 12 }, { 12, 9 }, { 12, 11 }, { 12, 10 }, { 14, 8 }, { 14, 9 }, { 14, 10 }, { 14, 11 }, { 14, 12 }, { 15, 10 }, { 4, 4 }, { 4, 16 }, { 6, 4 }, { 6, 16 } }) do
            bench.mob(crew, id, tile[1], tile[2], { damage = 100, cursed = true })
        end
        bench.ready(crew)
        for _, boon in ipairs(crew.orders.mend.boons or {}) do
            lead.buffs[boon.spell], mend.buffs[boon.spell] = crew.now + 1000000, crew.now + 1000000
        end
        tactics.review(crew)
        local action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(lead.vow.spells["극'백호참"] ~= nil, true, "resolved")
        bench.equal(action ~= nil and action.kind == "cast", false, "nothing to cast without mana")
        action = hands.act(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell, "공력주입", "the healer pours")
        bench.equal(action.target, "lead", "into the warrior")
        lead.mp, mend.mp = math.min(lead.max_mp, mend.mp), 0
        bench.ready(crew)
        action = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell, "극'백호참", "the cone goes out")
    end },
    { "a healer that could not stand through its charge pours only once it is guarded", function()
        local crew = bench.crew(21, 21)
        bench.join(crew, "lead", "warrior4", 10, 10, { mp = 0 })
        local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 5 } })
        bench.ready(crew)
        bench.equal(hands.pours(crew, mend, crew.orders.mend), "lead", "nothing near")
        bench.mob(crew, 1, 11, 13, { damage = mend.max_hp, hp = 20000000, max_hp = 20000000, aims = "mend" })
        bench.ready(crew)
        bench.equal(hands.pours(crew, mend, crew.orders.mend), nil, "a mob that fells it")
        bench.equal(hands.quench(crew, mend, crew.orders.mend), nil, "no charge either")
        mend.buffs[crew.orders.mend.guard.spell] = crew.now + 20000
        bench.equal(hands.pours(crew, mend, crew.orders.mend), "lead", "guarded")
    end },
    { "a healer keeps the mana of a raise while a fallen crewmate waits for one", function()
        local crew = bench.crew(21, 21)
        bench.join(crew, "lead", "warrior4", 10, 10, { mp = 0 })
        local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 5 } })
        local rest = bench.join(crew, "rest", "warrior4", 12, 13, { dead = true })
        bench.ready(crew)
        bench.equal(crew.lead, "lead", "lead")
        bench.equal(crew.rising.rest, "mend", "raiser")
        bench.equal(hands.pours(crew, mend, crew.orders.mend), nil, "a body to raise")
        mend.mp = crew.orders.mend.raise.mp - 1
        bench.equal(hands.pours(crew, mend, crew.orders.mend), "lead", "no mana for the raise anyway")
        rest.dead, mend.mp = nil, mend.max_mp
        bench.ready(crew)
        bench.equal(hands.pours(crew, mend, crew.orders.mend), "lead", "raised")
    end },
    { "a fallen crewmate this healer is not going to raise does not hold its pour back", function()
        local crew = bench.crew(21, 21)
        bench.join(crew, "lead", "warrior4", 10, 10, { mp = 0 })
        local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 5 } })
        local rest = bench.join(crew, "rest", "poet4", 12, 13, { dead = true })
        bench.ready(crew)
        bench.equal(crew.rising.rest, "rest", "raises itself")
        bench.equal(hands.pours(crew, mend, crew.orders.mend), "lead", "a body that raises itself")
        rest.mp = 0
        bench.ready(crew)
        bench.equal(crew.rising.rest, "mend", "raiser")
        bench.equal(hands.pours(crew, mend, crew.orders.mend), nil, "a body to raise")
        bench.mob(crew, 1, 13, 13, { acted = crew.now - 700 })
        bench.ready(crew)
        bench.equal(hands.doomed(crew, rest, hands.mending(mend, crew.orders.mend), "mend"), true, "doomed")
        bench.equal(hands.pours(crew, mend, crew.orders.mend), "lead", "a body that would fall at once")
    end },
    { "of two full healers one pours, the one about to charge first, also when the other's drinks are known only as not dry", function()
        local crew = bench.crew(21, 21)
        bench.join(crew, "lead", "warrior4", 10, 10, { mp = 0 })
        local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 3 } })
        local more = bench.join(crew, "more", "poet4", 12, 13, { stock = { ["동동주"] = 3 } })
        local function pourer()
            bench.ready(crew)
            local found = {}
            for _, healer in ipairs({ mend, more }) do
                found[#found + 1] = hands.pours(crew, healer, crew.orders[healer.name]) ~= nil and healer.name or nil
            end
            return table.concat(found, " ")
        end
        bench.equal(pourer(), "mend", "both full")
        more.mp = more.max_mp // 2
        bench.equal(pourer(), "more", "one about to charge")
        more.mp, more.stock = more.max_mp, {}
        bench.equal(pourer(), "mend", "one without a drink")
        mend.stock, mend.dry, more.stock = {}, false, { ["동동주"] = 3 }
        bench.equal(pourer(), "", "the other, not dry, comes first")
        mend.stock, mend.dry, mend.pouring = { ["동동주"] = 3 }, nil, true
        bench.equal(hands.pours(crew, more, crew.orders.more), nil, "a pour under way")
    end },
    { "a healer that poured is counted on for no heal until its charge refills it", function()
        local crew = bench.crew(21, 21)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10, { mp = 0 })
        local mend = bench.join(crew, "mend", "poet4", 10, 13, { stock = { ["동동주"] = 3 } })
        bench.join(crew, "more", "poet4", 12, 13)
        bench.ready(crew)
        local function counted()
            for _, flow in ipairs(tactics.relief(crew, lead)) do
                if flow.by == "mend" then
                    return true
                end
            end
            return false
        end
        bench.equal(counted(), true, "before")
        mend.pouring, mend.mp = true, 0
        bench.equal(counted(), false, "while pouring")
        bench.equal(#tactics.relief(crew, lead), 1, "the other healer stays")
        bench.equal(hands.quench(crew, mend, crew.orders.mend).kind, "drink", "drinks toward the charge")
        mend.mp, lead.mp = mend.max_mp, lead.max_mp
        hands.quench(crew, mend, crew.orders.mend)
        bench.equal(mend.pouring, nil, "cleared once refilled")
        mend.pouring, mend.bottled = true, nil
        hands.quench(crew, mend, crew.orders.mend)
        bench.equal(mend.pouring, nil, "cleared by a charge cast without a drink")
        bench.equal(counted(), true, "after")
    end },
    { "a striker spends no hp on strikes when its healer's attack deals more per cast than a heal feeds the strike", function()
        local crew = bench.crew(21, 21)
        bench.join(crew, "rogue", "rogue63", 10, 10)
        bench.join(crew, "mend", "mage99", 10, 13)
        bench.ready(crew)
        bench.equal(crew.lead, "rogue", "lead")
        bench.equal(crew.orders.rogue.strike, nil, "no strike")
        bench.equal(crew.orders.mend.legs, "follow", "mage follows")
        crew = bench.crew(21, 21)
        bench.join(crew, "rogue", "rogue63", 10, 10)
        bench.join(crew, "mend", "poet63", 10, 13)
        bench.ready(crew)
        bench.equal(crew.orders.rogue.strike.spell, "필살검무", "a poet feeds the strike")
    end },
    { "a rogue boxed in a dead end by its own healers vaults over one of them out of the pocket", function()
        local crew  = bench.crew(21, 21, { { 11, 10 }, { 10, 11 } })
        local rogue = bench.join(crew, "rogue", "rogue99", 10, 10, { swing = 500 })
        bench.join(crew, "mend", "poet4", 10, 9)
        bench.join(crew, "more", "poet4", 9, 10)
        bench.mob(crew, 1, 10, 8, { damage = 100 })
        bench.mob(crew, 2, 8, 10, { damage = 100 })
        rogue.buffs["삼중공격"] = crew.now + 100000
        rogue.buffs["분신"] = crew.now + 100000
        bench.ready(crew)
        bench.equal(crew.pocket ~= nil, true, "boxed")
        local action = hands.run(crew, rogue, crew.orders.rogue)
        bench.equal(action ~= nil and action.spell, "비영승보", "vault")
        bench.equal(action.face == field.toward(10, 10, 10, 9) or action.face == field.toward(10, 10, 9, 10), true, "faces a healer")
    end },
    { "a rogue with its swing ready vaults first wherever it lands, cloaked or not, since the vault is one more blow on the cast clock", function()
        local crew  = bench.crew()
        local rogue = bench.join(crew, "rogue", "rogue99", 10, 10, { swing = 500, mp = 0 })
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 100 })
        rogue.buffs["투명"] = crew.now + 100000
        bench.ready(crew)
        bench.equal(hands.act(crew, rogue, crew.orders.rogue).spell, "비영승보", "vault behind")
        rogue.vaulted = nil
        bench.mob(crew, 2, 10, 8, { damage = 100 })
        bench.ready(crew)
        bench.equal(hands.act(crew, rogue, crew.orders.rogue).spell, "비영승보", "vault to the side")
        rogue.vaulted = nil
        rogue.buffs["투명"] = nil
        rogue.ready["투명"] = crew.now + 100000
        bench.equal(hands.act(crew, rogue, crew.orders.rogue).spell, "비영승보", "vault with no cloak")
        rogue.vaulted = nil
        rogue.casting = crew.now + crew.beat
        bench.equal(hands.act(crew, rogue, crew.orders.rogue).kind, "swing", "the cast clock busy: swing")
    end },
    { "a rogue vaults over a mob that faces it, swings from behind a mob that faces away, and prefers the mob whose back it has", function()
        local crew  = bench.crew()
        local rogue = bench.join(crew, "rogue", "rogue99", 10, 10, { swing = 500, mp = 0 })
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 100, face = field.toward(10, 9, 10, 10) })
        rogue.buffs["투명"] = crew.now + 100000
        bench.ready(crew)
        local action = hands.act(crew, rogue, crew.orders.rogue)
        bench.equal(action.spell, "비영승보", "the mob faces me: vault to its back")
        rogue.vaulted = nil
        rogue.casting = crew.now + crew.beat
        bench.equal(hands.act(crew, rogue, crew.orders.rogue), nil, "the cast clock busy: the cloaked swing waits for the vault")
        rogue.poised = crew.now - crew.swing * 8
        bench.equal(hands.act(crew, rogue, crew.orders.rogue).kind, "swing", "but no longer than the bare swings the doubled cloak is worth")
        rogue.casting, rogue.poised = nil, nil
        crew.mobs[1].face = field.toward(10, 10, 10, 9)
        bench.equal(hands.act(crew, rogue, crew.orders.rogue).kind, "swing", "already behind it: swing")
        bench.mob(crew, 2, 11, 10, { damage = 100, hp = 1, face = field.toward(11, 10, 10, 10) })
        bench.ready(crew)
        action = hands.act(crew, rogue, crew.orders.rogue)
        bench.equal(action.spell, "비영승보", "another mob faces me: vault")
        bench.equal(action.face, field.toward(10, 10, 11, 10), "over the one that faces me")
        rogue.vaulted = nil
        rogue.casting = crew.now + crew.beat
        action        = hands.act(crew, rogue, crew.orders.rogue)
        bench.equal(action.kind, "swing", "the cast clock busy: swing")
        bench.equal(action.oid, 1, "at the mob whose back I have, not the weakest")
    end },
    { "a rogue already behind a mob vaults for one more blow when no cloak rides on the swing, and keeps a cloaked swing for the back", function()
        local crew  = bench.crew()
        local rogue = bench.join(crew, "rogue", "rogue99", 10, 10, { swing = 500, mp = 0 })
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 100, face = field.toward(10, 10, 10, 9) })
        rogue.ready["투명"] = crew.now + 100000
        bench.ready(crew)
        bench.equal(hands.act(crew, rogue, crew.orders.rogue).spell, "비영승보", "behind it with no cloak: vault")
        rogue.vaulted = nil
        rogue.buffs["투명"] = crew.now + 100000
        bench.equal(hands.act(crew, rogue, crew.orders.rogue).kind, "swing", "behind it cloaked: the cloaked swing lands on the back")
    end },
    { "a mage paralyses the mob beside a crewmate that would die within the window", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10, { hp = 300, mp = 0 })
        local mend = bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 2000, period = 1000 })
        bench.ready(crew)
        local action = hands.stun(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell, "마비", "paralyse")
        bench.equal(action.prey, 1, "the mob beside it")
        crew.mobs[1].marks = { ["마비"] = crew.now + 20000 }
        crew.mobs[1].casts = nil
        bench.equal(hands.stun(crew, mend, crew.orders.mend), nil, "not twice")
    end },
    { "a spell grips a mob as likely as it yields to it, and not at all while one of its kind is on it", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 9)
        local mob = crew.mobs[1]
        for _, case in ipairs({ { nil, 1 }, { { PARALYSIS = 0.25 }, 0.75 }, { { PARALYSIS = 0.5, SPELL = 0.5 }, 0.25 }, { { PARALYSIS = 1 }, 0 }, { { CURSE = 1 }, 1 } }) do
            mob.resists = case[1]
            bench.equal(tactics.grips(crew, mob, "마비"), case[2])
            bench.equal(tactics.grips(crew, mob, "만파지독"), case[2])
        end
        mob.resists = nil
        mob.marks   = { ["만파지독"] = crew.now + 7000 }
        bench.equal(tactics.grips(crew, mob, "마비"), 0, "held already")
        bench.equal(tactics.grips(crew, mob, "저주"), 1, "another kind")
    end },
    { "a mage paralyses no mob that never yields to it, for a mate, before a blast or on its way", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "mage99", 10, 10, { hp = 300, mp = 0 })
        local mend = bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 2000, period = 1000 })
        crew.mobs[1].resists = { PARALYSIS = 1 }
        bench.ready(crew)
        bench.equal(hands.stun(crew, mend, crew.orders.mend), nil, "nothing to hold")
        bench.mob(crew, 2, 11, 10, { damage = 2000, period = 1000 })
        bench.ready(crew)
        bench.equal((hands.stun(crew, mend, crew.orders.mend) or {}).prey, 2, "the one that yields")
        crew.mobs[2].casts = nil
        local shots        = { {
            gain = 10,
            net = 0,
            felled = {},
            toll = function(held)
                return (held[crew.mobs[1]] and 0 or 6) + (held[crew.mobs[2]] and 0 or 3)
            end
        } }
        bench.equal((hands.subdue(crew, mend, crew.orders.mend, shots, 0, 0) or {}).oid, 2, "only it is held before the shot")
        crew.mobs[2].resists = { PARALYSIS = 1 }
        bench.equal(hands.subdue(crew, mend, crew.orders.mend, shots, 0, 0), nil, "none is")
        for _, resists in ipairs({ {}, { PARALYSIS = 1 } }) do
            crew       = bench.crew()
            local lead = bench.join(crew, "lead", "mage4", 10, 10)
            bench.mob(crew, 1, 10, 9, { damage = 100000, hp = 10000000, max_hp = 10000000 })
            crew.mobs[1].marks, crew.mobs[1].resists = { ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }, resists
            lead.hp = 100
            lead.buffs["무장"], lead.buffs["보호"] = crew.now + 100000, crew.now + 100000
            lead.ready["지폭지술"] = crew.now + 100000
            lead.ready["폭류유성"] = crew.now + 100000
            bench.ready(crew)
            local spell = (hands.act(crew, lead, crew.orders.lead) or {}).spell
            bench.equal(spell == "마비" or spell == "만파지독", next(resists) == nil, tostring(spell))
        end
    end },
    { "an area paralysis counts and marks only the mobs that yield to it", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "warrior4", 5, 5)
        bench.join(crew, "mid", "poet4", 10, 5)
        local mage = bench.join(crew, "mage", "mage4", 10, 9)
        for id, at in ipairs({ { 6, 5 }, { 4, 5 }, { 5, 6 }, { 5, 4 }, { 11, 5 }, { 9, 5 }, { 10, 6 }, { 10, 4 } }) do
            bench.mob(crew, id, at[1], at[2])
        end
        bench.ready(crew)
        for _, member in pairs(crew.members) do
            member.peril, member.verge, member.cornered = member == mage and crew.pace * crew.horizon * 2 or crew.beat * 6, nil, nil
        end
        for id = 5, 8 do
            crew.mobs[id].resists = { PARALYSIS = 1 }
        end
        bench.equal(hands.snare(crew, mage, crew.orders.mage), nil, "the four that yield are stunned in time")
        crew.mobs[5].resists, crew.mobs[6].resists, crew.mobs[7].resists = nil, nil, nil
        bench.equal((hands.snare(crew, mage, crew.orders.mage) or {}).spell, "만파지독", "seven are not")
        bench.equal(tactics.pending(crew, crew.mobs[5], "마비"), true, "caught")
        bench.equal(tactics.pending(crew, crew.mobs[8], "마비"), false, "never caught")
    end },
    { "a mage waits out the server's buff tick before paralysing a mob whose area stun just ran out", function()
        local tick = require("crew.data.combat").buff_tick
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10, { hp = 300, mp = 0 })
        local mend = bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 2000, period = 1000 })
        bench.ready(crew)
        crew.mobs[1].marks = { ["만파지독"] = crew.now - 1 }
        bench.equal(tactics.stilled(crew, crew.mobs[1]), false, "the mob counts as free")
        bench.equal(hands.stun(crew, mend, crew.orders.mend), nil, "the server may still hold the area stun")
        crew.mobs[1].marks = { ["만파지독"] = crew.now - tick }
        local action = hands.stun(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.spell, "마비", "paralyse after the tick")
    end },
    { "a mage poisons a mob only when the poison deals more over the mob's life than its best cast now", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "mage99", 10, 10)
        local mend = bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 6, { damage = 10, hp = 50000, max_hp = 50000 })
        bench.ready(crew)
        local action = conjured(crew, mend, crew.orders.mend, 0)
        bench.equal(action ~= nil and action.spell, "중독", "a mob the poison wears down")
        crew.mobs[1].marks = { ["중독"] = crew.now + 30000 }
        local next = conjured(crew, mend, crew.orders.mend, 0)
        bench.equal(next ~= nil and next.spell ~= "중독", true, "then damage")
        crew.mobs[1] = nil
        bench.mob(crew, 2, 10, 6, { damage = 10, hp = 2000, max_hp = 2000 })
        bench.ready(crew)
        local weak = conjured(crew, mend, crew.orders.mend, 0)
        bench.equal(weak ~= nil and weak.spell ~= "중독", true, "a weak mob dies to one cast sooner")
    end },
    { "a mage poisons a mob it cannot fell in one cast before it drains, the stronger poison first", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        bench.join(crew, "mend", "mage4", 10, 13)
        bench.mob(crew, 2, 17, 10, { damage = 10, hp = 10000000, max_hp = 10000000 })
        bench.ready(crew)
        crew.crowds = { ["지폭지술"] = { sum = 3, count = 1 }, ["삼매진화"] = { sum = 3, count = 1 }, ["폭류유성"] = { sum = 3, count = 1 } }
        local action = conjured(crew, lead, crew.orders.lead, 0)
        bench.equal(action ~= nil and action.spell, "노도성황", "the uncapped poison")
        lead.ready["노도성황"] = crew.now + 255000
        lead.ready["탈명사식'지"] = crew.now + 120000
        local next = conjured(crew, lead, crew.orders.lead, 0)
        bench.equal(next ~= nil and next.spell, "중독", "the capped one still goes on before the drain")
        crew.mobs[2].hp = 150
        local last      = conjured(crew, lead, crew.orders.lead, 0)
        bench.equal(last == nil or last.spell ~= "중독", true, "no poison on a mob one cast fells")
    end },
    { "a member whose only heal is on itself heals itself instead of waiting for its hp to come back", function()
        local crew = bench.crew()
        local kit  = { ["누리의기원"] = true, ["바다의기원"] = true, ["백열장"] = true }
        bench.join(crew, "lead", "poet4", 10, 10, { spells = kit, hp = 900, max_hp = 900, mp = 600, max_mp = 600 })
        local hurt = bench.join(crew, "hurt", "poet4", 12, 10, { spells = kit, hp = 100, max_hp = 900, mp = 600, max_mp = 600 })
        bench.ready(crew)
        local action = hands.run(crew, hurt, crew.orders.hurt)
        bench.equal(action ~= nil and action.spell, "바다의기원", "the larger self heal")
        hurt.hp = 880
        action  = hands.run(crew, hurt, crew.orders.hurt)
        bench.equal(action ~= nil and action.spell == "바다의기원", false, "not for less than one heal")
        hurt.mp = 0
        hurt.hp = 100
        action  = hands.run(crew, hurt, crew.orders.hurt)
        bench.equal(action ~= nil and action.spell == "바다의기원", false, "not without the mana")
        hurt.stock = { ["동동주"] = 10 }
        bench.ready(crew)
        action = hands.run(crew, hurt, crew.orders.hurt)
        bench.equal(action ~= nil and action.item, "동동주", "drinks for it when it has a drink")
    end },
    { "a member with a small heal and no charge drinks when its mana falls under the heal instead of waiting", function()
        local crew = bench.crew(30, 20)
        local kit  = { ["누리의기원"] = true, ["대지의기원"] = true, ["백열장"] = true }
        local lead = bench.join(crew, "lead", "rogue35", 14, 8, { spells = kit, hp = 1032, max_hp = 1064, mp = 41, max_mp = 511 })
        bench.join(crew, "mate", "rogue35", 13, 8, { spells = kit, hp = 1032, max_hp = 1064, mp = 41, max_mp = 511 })
        for oid, spot in ipairs({ { 17, 10 }, { 17, 9 }, { 18, 10 } }) do
            bench.mob(crew, oid, spot[1], spot[2], { damage = 20, hp = 300, max_hp = 300, attack = "NONE", period = 2000 })
        end
        lead.stock = { ["홍주"] = 259 }
        bench.ready(crew)
        local action = hands.run(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.item, "홍주", "drinks")
        lead.stock = {}
        bench.ready(crew)
        bench.equal(hands.run(crew, lead, crew.orders.lead), nil, "nothing to drink")
    end },
    { "a mage casts at the mob that would hit it soonest and falls in fewest casts, before a far one", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10)
        bench.mob(crew, 1, 12, 10, { damage = 400, hp = 900000, max_hp = 900000 })
        bench.mob(crew, 2, 10, 12, { damage = 400, hp = 300, max_hp = 9000 })
        bench.mob(crew, 3, 18, 10, { damage = 400, hp = 300, max_hp = 9000 })
        bench.ready(crew)
        for _, mob in pairs(crew.mobs) do
            mob.marks = { ["중독"] = crew.now + 30000 }
        end
        local action = conjured(crew, lead, crew.orders.lead, 0)
        bench.equal(action ~= nil and action.prey, 2, "the one a cast fells among those about to hit")
        crew.mobs[2] = nil
        action       = conjured(crew, lead, crew.orders.lead, 0)
        bench.equal(action ~= nil and action.prey, 1, "the near threat before a far one a cast fells")
        crew.mobs[1].still = crew.now + 20000
        action             = conjured(crew, lead, crew.orders.lead, 0)
        bench.equal(action ~= nil and action.prey, 3, "with none about to hit, the one fewest casts fell")
    end },
    { "a striker with two mobs beside it swings at the one that falls in fewer blows", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior63", 10, 10)
        bench.mob(crew, 1, 11, 10, { damage = 10, hp = 900000, max_hp = 900000 })
        bench.mob(crew, 2, 10, 11, { damage = 10, hp = 1, max_hp = 900000 })
        bench.ready(crew)
        local best = hands.foe(crew, lead, crew.orders.lead)
        bench.equal(best ~= nil and best.oid, 2, "the one a blow fells")
    end },
    { "a mage that can charge spends a cast on the spell that deals most, and a healing mage may use the burst around it too", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10)
        bench.join(crew, "mend", "mage99", 10, 13)
        for oid, at in ipairs({ { 9, 10 }, { 11, 10 }, { 10, 11 }, { 10, 9 } }) do
            bench.mob(crew, oid, at[1], at[2], { damage = 10, hp = 3000, max_hp = 3000 })
            crew.mobs[oid].marks = { ["중독"] = crew.now + 30000 }
        end
        bench.ready(crew)
        lead.ready["헬파이어"] = crew.now + 10000
        lead.ready["지폭지술"] = crew.now + 10000
        lead.ready["삼매진화"] = crew.now + 10000
        local action = conjured(crew, lead, crew.orders.lead, 0)
        bench.equal(action ~= nil and action.spell, "극진화열참주'첨", "the cross around it hits four")
        bench.equal(conjured(crew, lead, crew.orders.lead, lead.mp), nil, "nothing while the mana is kept")
        local wide = false
        for _, nuke in ipairs(crew.orders.mend.nukes) do
            wide = wide or nuke.shape == "cross"
        end
        bench.equal(wide, true, "a healer holds the burst")
        for oid = 1, 4 do
            crew.mobs[oid] = nil
        end
        bench.mob(crew, 5, 10, 6, { damage = 10, hp = 50000, max_hp = 50000 })
        crew.mobs[5].marks = { ["중독"] = crew.now + 30000 }
        bench.ready(crew)
        lead.ready["헬파이어"] = crew.now
        bench.equal(conjured(crew, lead, crew.orders.lead, 0).spell, "헬파이어", "the drain at full mana deals most in one cast")
    end },
    { "a mage herds for its sight burst like a warrior for its roar: it keeps its mana, mends itself and fires once the pack is in", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        bench.join(crew, "mend", "mage4", 10, 13)
        crew.map = 1825
        for oid, at in ipairs({ { 14, 10 }, { 6, 10 }, { 10, 6 } }) do
            bench.mob(crew, oid, at[1], at[2], { damage = 10, hp = 10000000, max_hp = 10000000 })
            crew.mobs[oid].marks = { ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
        end
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.spell, "지폭지술", "the burst with the shorter cooldown is planned")
        bench.equal(crew.orders.lead.steady ~= nil and crew.orders.lead.strike == nil, true, "the vanguard without a strike keeps the healer's hands")
        crew.blast.fire, crew.blast.held = true, 3
        local fired = hands.act(crew, lead, crew.orders.lead)
        bench.equal(fired ~= nil and fired.spell, "지폭지술", "fires once the pack is in")
    end },
    { "a mage alone plans its sight burst on its own mending", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        crew.map   = 1825
        for oid, at in ipairs({ { 14, 10 }, { 6, 10 }, { 10, 6 } }) do
            bench.mob(crew, oid, at[1], at[2], { damage = 10, hp = 10000000, max_hp = 10000000 })
            crew.mobs[oid].marks = { ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
        end
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.spell, "지폭지술", "no healer is needed for the plan")
        lead.mp = 0
        bench.ready(crew)
        bench.equal(crew.blast, nil, "nothing is planned once it cannot mend itself")
    end },
    { "a blast that a charge fills first is worth what it deals at full mana while the charge can be cast", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10, { stock = { ["홍주"] = 10 } })
        crew.map   = 1825
        for oid, at in ipairs({ { 14, 10 }, { 6, 10 }, { 10, 6 } }) do
            bench.mob(crew, oid, at[1], at[2], { damage = 10, hp = 10000000, max_hp = 10000000 })
            crew.mobs[oid].marks = { ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
        end
        lead.mp = lead.max_mp // 2
        bench.ready(crew)
        local whole = 3 * lead.max_mp * 3 // 2
        bench.equal(crew.blast ~= nil and crew.blast.best.value, whole, "half its mana left, the charge fills it before the blast")
        lead.mp = 0
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.best.value, whole, "a drink and the charge fill an empty one, so the plan stands")
        crew.blast.fire = true
        lead.mp         = 50
        local action    = hands.act(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell, "공력증강", "it is not fired at the mana left")
        lead.mp    = lead.max_mp // 2
        lead.stock = {}
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.mana, lead.max_mp, "mana enough for the charge needs no drink")
        lead.mp = 0
        bench.ready(crew)
        bench.equal(crew.blast, nil, "with nothing to drink an empty one is not filled")
    end },
    { "a blast is worth what it deals at the mana left when the charge would fell its caster", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10, { stock = { ["홍주"] = 10 } })
        crew.map   = 1825
        for oid, at in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 6 } }) do
            bench.mob(crew, oid, at[1], at[2], { damage = 200000, hp = 10000000, max_hp = 10000000 })
            crew.mobs[oid].marks = { ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
        end
        lead.mp = lead.max_mp // 2
        bench.ready(crew)
        local cost = crew.orders.lead.charge.cost
        bench.equal(tactics.stands(crew, lead, crew.orders.lead, lead.hp - cost), false, "the charge would leave it to die")
        bench.equal(tactics.refills(crew, lead, crew.orders.lead), false, "so no charge is counted on")
    end },
    { "a loaded blast goes out before a paralysis once it stops more blows or no paralysis keeps its caster standing", function()
        local function scene(count, hp, damage, fire)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "mage4", 10, 10)
            crew.map   = 1825
            for oid, at in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 11 }, { 10, 9 }, { 12, 10 }, { 8, 10 }, { 10, 12 }, { 10, 8 }, { 11, 11 }, { 9, 9 }, { 11, 9 }, { 9, 11 } }) do
                if oid <= count then
                    bench.mob(crew, oid, at[1], at[2], { damage = damage, hp = hp, max_hp = 10000000 })
                    crew.mobs[oid].marks = { ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
                end
            end
            lead.buffs["무장"], lead.buffs["보호"] = crew.now + 100000, crew.now + 100000
            bench.ready(crew)
            bench.equal(crew.blast ~= nil and crew.blast.spell, "지폭지술", "the burst is planned")
            crew.blast.fire, crew.blast.held = fire, count
            lead.hp = 100
            lead.ready["만파지독"] = crew.now + 100000
            tactics.measure(crew)
            return crew, lead, hands.act(crew, lead, crew.orders.lead) or {}
        end
        local _, _, felling = scene(12, 1000000, 13000, true)
        bench.equal(felling.spell, "지폭지술", "it fells the mobs about to strike in one cast")
        local _, lead, enduring = scene(12, 10000000, 13000, true)
        bench.equal(lead.fend.need >= lead.hp, true, "paralysis alone does not keep it standing")
        bench.equal(enduring.spell, "지폭지술", "so the pack is not lost with its caster")
        local _, waiting, unfired = scene(12, 1000000, 13000, false)
        bench.equal(unfired.spell ~= "지폭지술" and (waiting.fend.act or {}).kind ~= "blast", true, "a plan still gathering is not fired by it")
        local crew, calm, alone = scene(1, 10000000, 13000, true)
        bench.equal(calm.fend.need, 0, "one mob is held by a paralysis")
        bench.equal(alone.spell == "마비" or alone.spell == "만파지독", true, "so it is held first")
        crew.mobs[1].marks["마비"] = crew.now + 20000
        tactics.measure(crew)
        bench.equal((hands.act(crew, calm, crew.orders.lead) or {}).spell, "지폭지술", "and the blast follows")
    end },
    { "a mage that leads meets a mob on its way with a kill or a paralysis instead of its own mending", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        bench.mob(crew, 1, 10, 7, { damage = 100000, hp = 10000000, max_hp = 10000000 })
        crew.mobs[1].marks = { ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
        lead.hp = 100
        lead.buffs["무장"], lead.buffs["보호"] = crew.now + 100000, crew.now + 100000
        bench.ready(crew)
        lead.ready["지폭지술"] = crew.now + 100000
        lead.ready["폭류유성"] = crew.now + 100000
        bench.ready(crew)
        local coming = hands.act(crew, lead, crew.orders.lead)
        bench.equal(coming ~= nil and coming.spell ~= "현자의기원", true, "no cast goes to mending while the mob can be killed or paralysed before it strikes")
        bench.equal(lead.fend.need, 0, "nothing is left to stand")
        crew.mobs[1].x, crew.mobs[1].y = 10, 9
        crew.mobs[1].marks             = { ["마비"] = crew.now + 20000, ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
        bench.ready(crew)
        local still = hands.act(crew, lead, crew.orders.lead)
        bench.equal(still ~= nil and still.spell ~= "현자의기원", true, "nothing is mended while the only mob beside it cannot move")
    end },
    { "a mage lays no paralysis on a mob that still bears one, however soon it wakes", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        bench.mob(crew, 1, 10, 9, { damage = 100000, hp = 10000000, max_hp = 10000000 })
        lead.hp = 100
        lead.buffs["무장"], lead.buffs["보호"] = crew.now + 100000, crew.now + 100000
        for _, left in ipairs({ 2500, -500 }) do
            crew.mobs[1].marks = { ["마비"] = crew.now + left, ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
            crew.mobs[1].casts = nil
            bench.ready(crew)
            lead.ready["지폭지술"] = crew.now + 100000
            lead.ready["폭류유성"] = crew.now + 100000
            bench.ready(crew)
            bench.equal((lead.fend.act or {}).kind ~= "snare", true, "the server refuses it")
            local spell = (hands.act(crew, lead, crew.orders.lead) or {}).spell
            bench.equal(spell ~= "만파지독" and spell ~= "마비", true, "so it is not cast")
        end
    end },
    { "a mage paralyses the mob awake beside it while another beside it still bears a paralysis", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        bench.mob(crew, 1, 10, 9, { damage = 13000, hp = 10000000, max_hp = 10000000 })
        bench.mob(crew, 2, 11, 10, { damage = 13000, hp = 10000000, max_hp = 10000000 })
        lead.hp = 100
        lead.buffs["무장"], lead.buffs["보호"] = crew.now + 100000, crew.now + 100000
        crew.mobs[1].marks = { ["마비"] = crew.now + 500, ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
        crew.mobs[2].marks = { ["중독"] = crew.now + 30000, ["노도성황"] = crew.now + 30000 }
        bench.ready(crew)
        for _, spell in ipairs({ "지폭지술", "폭류유성", "만파지독" }) do
            lead.ready[spell] = crew.now + 100000
        end
        bench.ready(crew)
        bench.equal((lead.fend.act or {}).oid, 2, "the plan names the mob the server would let it paralyse")
        local action = hands.act(crew, lead, crew.orders.lead) or {}
        bench.equal(action.spell == "마비" and action.prey, 2, "and it is cast at once")
    end },
    { "floors alike in mobs and density are weighed once when a blast is saved for the floors ahead", function()
        local tactics    = require("crew.tactics")
        local yield      = require("crew.yield")
        local crew, lead = trio()
        roaring(crew, lead)
        crew.map    = 1289
        crew.onward = { map = 1290 }
        crew.ratios = { [1290] = 0.5 }
        bench.ready(crew)
        local order  = crew.orders[lead.name]
        local kinds  = {}
        local count  = 1
        for _, floor in ipairs(yield.ground(crew.map)) do
            local kind = yield.kind(floor)
            if floor.map ~= crew.map and kinds[kind] == nil then
                kinds[kind], count = true, count + 1
            end
        end
        local margin = tactics.margin
        local calls  = 0
        tactics.margin = function(...)
            calls = calls + 1
            return margin(...)
        end
        local ok = pcall(tactics.saves, crew, order.blasts[1], tactics.standing(crew, crew.map), 0.3, lead, order, 0)
        tactics.margin = margin
        bench.equal(ok, true, "weighed")
        bench.equal(#yield.ground(crew.map) > 900 and calls <= count + 1, true, "one for each kind of floor: " .. calls)
    end },
    { "a spell that strikes every mob beside its caster is credited on each of them", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        for oid, tile in ipairs({ { 10, 9 }, { 11, 10 }, { 14, 10 } }) do
            bench.mob(crew, oid, tile[1], tile[2], { damage = 100, hp = 10000000, max_hp = 10000000 })
        end
        bench.ready(crew)
        local order = crew.orders.lead
        local cross = nil
        for _, nuke in ipairs(order.casts) do
            cross = nuke.shape == "cross" and nuke.delay == nil and nuke or cross
        end
        crew.orders.lead = setmetatable({ casts = { cross }, poisons = {} }, { __index = order })
        local cast   = hands.conjure(crew, lead, crew.orders.lead, 0, 0)
        local action = cast()
        bench.equal(action.spell, cross.spell, "the spell around it")
        for oid = 1, 2 do
            bench.equal(((crew.mobs[oid].dealt or {}).lead or 0) > 0, true, "credited on mob " .. oid)
        end
        bench.equal((crew.mobs[3].dealt or {}).lead, nil, "not on the one it does not reach")
    end },
    { "a blast is saved on a thin floor for fuller ones ahead, not on a full floor nor with no floor ahead", function()
        local tactics    = require("crew.tactics")
        local crew, lead = trio()
        roaring(crew, lead)
        crew.map    = 1576
        crew.onward = { map = 1577 }
        crew.ratios = {}
        for _, floor in ipairs(require("crew.yield").ground(crew.map)) do
            crew.ratios[floor.map] = 1
        end
        bench.ready(crew)
        local order = crew.orders[lead.name]
        local site  = tactics.standing(crew, crew.map)
        local function saves(present)
            return tactics.saves(crew, order.blasts[1], site, present, lead, order, 0)
        end
        bench.equal(saves(0.3), true, "a third of the mobs here, the floors ahead full: saved")
        bench.equal(saves(1), false, "as full as the floors ahead: used")
        crew.onward = nil
        bench.equal(saves(0.3), false, "no floor ahead: used")
    end },
    { "a way out is tried again only while one more try can still change what it is worth by more than it costs", function()
        local breach  = require("crew.breach")
        local crew    = bench.crew(40, 40)
        local lead    = bench.join(crew, "lead", "warrior4", 20, 20)
        roaring(crew, lead)
        bench.mob(crew, 1, 21, 20)
        bench.ready(crew)
        local goals   = { crew.field.width * 20 + 30 }
        local trial   = breach.trial
        local count   = 0
        breach.trial  = function()
            count = count + 1
            return count % 2 == 0 and { dead = true, after = 1000, hp = 0, felled = 0, first = 1 } or { at = goals[1], after = 1000, hp = lead.hp, felled = 1, first = 1 }
        end
        local ok, way = pcall(breach.weigh, crew, lead, crew.orders.lead, { goals = goals, steps = require("crew.field").airy(crew.field, goals) }, {
            held = 5,
            each = 1000000,
            cost = 100,
            scale = function(hp) return hp / lead.hp end,
            far = 10 * crew.pace,
            room = 5,
            sure = {},
            fetched = {},
            led = { 1000, 1000, 1000, 1000, 1000 }
        })
        breach.trial = trial
        bench.equal(ok, true, "weighed")
        bench.equal(way.count > 2 and way.count < 60, true, "a few dozen tries, not hundreds: " .. tostring(way.count))
    end },
    { "a plan given up is gathered for again once going on is worth more than when it was given up, with a mob awake beside the crew or not", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        roaring(crew)
        crew.map, crew.onward = 1578, { map = 1579, target = 1579 }
        for oid, tile in ipairs({ { 12, 10 }, { 10, 12 }, { 12, 12 } }) do
            bench.mob(crew, oid, tile[1], tile[2], { id = 1 })
        end
        bench.ready(crew)
        local spot  = { 10 * crew.field.width + 15 }
        local spare = {
            by = "lead",
            plan = crew.orders.lead.blasts[1],
            crowd = { crew.mobs[1], crew.mobs[2], crew.mobs[3] },
            trail = { goals = spot, steps = require("crew.field").airy(crew.field, spot) }
        }
        spare.worth = tactics.regains(crew, spare, lead, crew.orders.lead)
        bench.equal(tactics.resumes(crew, spare, lead, 3), false, "nothing has changed")
        bench.mob(crew, 4, 9, 10, { id = 1 })
        bench.mob(crew, 5, 11, 12, { id = 1 })
        bench.ready(crew)
        bench.equal(tactics.regains(crew, spare, lead, crew.orders.lead) > spare.worth, true, "two more in its reach are worth more")
        bench.equal(tactics.resumes(crew, spare, lead, 5), true, "again, though one is awake beside the owner")
        bench.equal(tactics.resumes(crew, spare, lead, 5), false, "the same ring is weighed once")
        spare.mark    = nil
        local saves   = tactics.saves
        tactics.saves = function()
            return true
        end
        local few     = tactics.resumes(crew, spare, lead, 5)
        tactics.saves = saves
        bench.equal(few, false, "too few mobs are left on this floor")
    end },
    { "a mate follows the blast plan its owner posts and never begins, fires or gives up one by itself", function()
        local crew = bench.crew()
        bench.join(crew, "lead", "mage4", 10, 10)
        local mate = bench.join(crew, "mate", "mage4", 12, 10)
        roaring(crew)
        for oid = 1, 13 do
            bench.mob(crew, oid, 8 + oid % 5, 5 + oid // 5)
        end
        crew.self, crew.chief, crew.heard = "mate", "lead", {}
        mate.ready["지폭지술"], mate.ready["폭류유성"] = crew.now + 1000000, crew.now + 1000000
        bench.ready(crew)
        bench.equal(crew.blast, nil, "nothing is planned for the owner before it says so")
        for _, fire in ipairs({ false, true, false }) do
            crew.heard = { lead = { blast = { spell = "폭류유성", since = crew.now - 9000, fire = fire } } }
            bench.ready(crew)
            bench.equal(crew.blaster, "lead", "the one that posts owns it")
            bench.equal(crew.blast.spell, "폭류유성", "with the spell it posts, not the shorter one")
            bench.equal(crew.blast.since, crew.now - 9000, "since the time it posts")
            bench.equal(crew.blast.fire, fire, "fired only when it says so")
            bench.equal(crew.firing, fire, "which the crew follows")
            bench.equal(crew.blast.held > 0, true, "what is gathered is still seen by the mate")
        end
        crew.heard = {}
        bench.ready(crew)
        bench.equal(crew.blast, nil, "over with the post")
    end },
    { "a mate follows a physical blast its owner posts even with the healer of the aura down", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend = bench.join(crew, "mend", "poet4", 10, 13)
        bench.join(crew, "more", "poet4", 12, 13, { spells = {} })
        roaring(crew, lead)
        mend.spells["파력무참"] = true
        for oid = 1, 13 do
            bench.mob(crew, oid, 8 + oid % 5, 5 + oid // 5)
        end
        crew.self, crew.chief = "more", "lead"
        crew.members.more.spells["파력무참"] = nil
        mend.dead = true
        crew.heard = { lead = { blast = { spell = "포효검황", since = crew.now - 1000, fire = true } } }
        bench.ready(crew)
        bench.equal(crew.blaster, "lead", "the posted plan stands")
        bench.equal(crew.firing, true, "and its firing is heard")
    end },
    { "of two blast plans begun at once the crew keeps the earlier, and a spell given up by one is not begun by the other", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage4", 10, 10)
        bench.join(crew, "mate", "mage4", 12, 10)
        roaring(crew)
        for oid = 1, 13 do
            bench.mob(crew, oid, 8 + oid % 5, 5 + oid // 5)
        end
        crew.self, crew.chief, crew.heard = "mate", "lead", {}
        bench.ready(crew)
        bench.equal(crew.blast, nil, "the lead with a blast ready begins, so the mate waits for its post")
        lead.ready["지폭지술"], lead.ready["폭류유성"] = crew.now + 1000000, crew.now + 1000000
        bench.ready(crew)
        bench.equal(crew.blaster, "mate", "with the lead's blasts cooling the mate begins its own")
        crew.now = crew.now + 100
        lead.ready["지폭지술"], lead.ready["폭류유성"] = 0, 0
        bench.ready(crew)
        bench.equal(crew.blaster, "mate", "and keeps it when the lead's come back")
        local own, since = crew.blast.spell, crew.blast.since
        for _, case in ipairs({ { 1, "mate" }, { 0, "lead" }, { -1, "lead" } }) do
            crew.heard = { lead = { blast = { spell = own, since = since + case[1], fire = false } } }
            crew.blast, crew.blaster = { spell = own, since = since, reach = crew.blast.reach, steps = 0, harm = 0, x = 12, y = 10, ratio = 1, start = 1 }, "mate"
            bench.equal(tactics.pledged(crew) or "mate", case[2], "begun " .. case[1] .. " ms apart")
        end
        crew.members.lead.dead = true
        bench.equal(tactics.pledged(crew), nil, "a fallen owner's plan is over")
        crew.members.lead.dead   = false
        crew.blast, crew.blaster = nil, nil
        crew.heard               = { lead = { spared = { ["지폭지술"] = true, ["폭류유성"] = true } } }
        bench.ready(crew)
        bench.equal(crew.blast, nil, "given up by the other")
        lead.ready["지폭지술"], lead.ready["폭류유성"] = crew.now + 1000000, crew.now + 1000000
        bench.ready(crew)
        bench.equal(crew.blast, nil, "nor begun by the mate alone")
        crew.heard = {}
        bench.ready(crew)
        bench.equal(crew.blaster, "mate", "until the other lets it go")
    end },
    { "a mage with no guard paralyses the mob it cannot stand before it charges", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10, { mp = 200 })
        bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = 10, hp = 50000, max_hp = 50000 })
        bench.ready(crew)
        bench.equal(hands.quench(crew, lead, crew.orders.lead).spell, "공력증강", "a mob it stands through the charge is left alone")
        crew.mobs[1].damage = lead.max_hp
        bench.ready(crew)
        local action = hands.quench(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell, "마비", "paralyse first")
        crew.mobs[1].marks = { ["마비"] = crew.now + 20000 }
        bench.ready(crew)
        bench.equal(hands.quench(crew, lead, crew.orders.lead).spell, "공력증강", "then charge")
    end },
    { "a mage with no guard does not paralyse a mob that never yields to it before it charges", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10, { mp = 400 })
        bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 9, { damage = lead.max_hp, hp = 50000, max_hp = 50000 })
        for _, case in ipairs({ { { PARALYSIS = 1 }, false }, { { SPELL = 1 }, false }, { { CURSE = 1 }, true } }) do
            crew.mobs[1].resists, crew.mobs[1].casts = case[1], nil
            bench.ready(crew)
            local act = hands.quench(crew, lead, crew.orders.lead)
            bench.equal(act ~= nil and act.spell == "마비", case[2], next(case[1]))
        end
        for _, case in ipairs({ { 0.5, 1, true }, { 0.5, 0.5, true }, { 0.9, 1, true } }) do
            local mob              = crew.mobs[1]
            mob.resists, mob.casts = { PARALYSIS = case[1] }, nil
            mob.acted, mob.period  = crew.now, crew.beat * case[2]
            lead.mp                = 1000
            bench.ready(crew)
            local kept     = tactics.stands
            tactics.stands = function()
                return false
            end
            local ok, act  = pcall(hands.quench, crew, lead, crew.orders.lead)
            tactics.stands = kept
            bench.equal(ok and act ~= nil and act.spell == "마비", case[3], case[1] .. " resisted, struck in " .. case[2] .. " turns")
        end
        lead.mp = 400
        crew.mobs[1].resists, crew.mobs[1].casts = { PARALYSIS = 1 }, nil
        bench.mob(crew, 2, 9, 10, { damage = lead.max_hp, hp = 50000, max_hp = 50000 })
        bench.ready(crew)
        bench.equal(hands.quench(crew, lead, crew.orders.lead).prey, 2, "the one that yields")
    end },
    { "a mage with no guard paralyses a mob that walks up and strikes within its charge", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10, { mp = 200 })
        bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 8, { damage = lead.max_hp, hp = 50000, max_hp = 50000 })
        crew.mobs[1].period, crew.mobs[1].acted = crew.pace, crew.now - crew.pace
        bench.ready(crew)
        local action = hands.quench(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell, "마비", "paralyse the mob two tiles away")
    end },
    { "a striking mage out of mana drinks up to its charge and then charges", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "mage99", 10, 10, { mp = 0, stock = { ["홍주"] = 50 } })
        bench.join(crew, "mend", "mage99", 10, 13)
        bench.mob(crew, 1, 10, 5, { damage = 10, hp = 50000, max_hp = 50000 })
        bench.ready(crew)
        local charge = crew.orders.lead.charge
        bench.equal(charge ~= nil and charge.spell, "공력증강", "the striking mage holds its charge")
        local drunk = 0
        local action = hands.act(crew, lead, crew.orders.lead)
        while action ~= nil and action.kind == "drink" and drunk < 50 do
            drunk = drunk + 1
            lead.mp = lead.mp + supplies[action.item].mp
            lead.stock[action.item] = lead.stock[action.item] - 1
            action = hands.act(crew, lead, crew.orders.lead)
        end
        bench.equal(drunk > 0, true, "drinks first")
        bench.equal(action ~= nil and action.spell, "공력증강", "charges once the mana allows it")
        bench.equal(lead.mp >= charge.mp and lead.mp < charge.mp + supplies["홍주"].mp, true, "drinks no more than the charge needs")
        lead.mp = lead.max_mp
        lead.bottled = nil
        bench.equal(hands.act(crew, lead, crew.orders.lead).spell ~= "공력증강", true, "a full bar fights")
    end },
    { "the first ready healer lays the area curse on a crowd it sees only when the crew cannot last while each mob is cursed alone", function()
        local crew, lead, mend, more = trio()
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        local spots = { { 11, 10 }, { 9, 10 }, { 10, 9 }, { 10, 11 }, { 6, 6 }, { 7, 6 }, { 8, 6 }, { 12, 6 }, { 13, 6 }, { 14, 6 }, { 6, 7 }, { 14, 7 } }
        for oid, at in ipairs(spots) do
            bench.mob(crew, oid, at[1], at[2])
        end
        bench.ready(crew)
        bench.equal(hands.hush(crew, mend, crew.orders.mend), nil, "a full striker outlasts the single curses")
        lead.hp = lead.max_hp // 20
        bench.ready(crew)
        bench.equal((hands.hush(crew, mend, crew.orders.mend) or {}).spell, "귀염추혼소", "a weak striker does not")
        bench.equal(hands.hush(crew, more, crew.orders.more), nil, "only the first ready healer casts it")
        mend.ready["귀염추혼소"] = crew.now + 30000
        bench.equal((hands.hush(crew, more, crew.orders.more) or {}).spell, "귀염추혼소", "the next ready healer takes over while the first cools")
        for oid = 1, 3 do
            crew.mobs[oid].cursed = true
        end
        bench.equal(hands.hush(crew, more, crew.orders.more), nil, "too few uncursed mobs left")
    end },
    { "no area curse while the crowd is still far away", function()
        local crew, lead, mend = trio()
        for _, member in ipairs({ lead, mend, crew.members.more }) do
            warded(crew, member)
        end
        lead.hp = lead.max_hp // 20
        for oid = 1, crew.catch + 2 do
            bench.mob(crew, oid, 2 + oid % 4, 18 + oid // 6)
        end
        bench.ready(crew)
        bench.equal(hands.hush(crew, mend, crew.orders.mend), nil, "the crowd needs longer to come than the single curses take")
    end },
    { "a mage pins every beset mate at once only when one by one stuns would come too late for one of them", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 5, 5)
        local mid  = bench.join(crew, "mid", "poet4", 10, 5)
        local far  = bench.join(crew, "far", "poet4", 15, 5)
        local mage = bench.join(crew, "mage", "mage4", 10, 9)
        local oid  = 0
        for _, member in ipairs({ lead, mid, far }) do
            for step = 1, 4 do
                oid = oid + 1
                bench.mob(crew, oid, member.x + ({ 1, -1, 0, 0 })[step], member.y + ({ 0, 0, 1, -1 })[step])
            end
        end
        bench.ready(crew)
        local function perils(values)
            for name, value in pairs(values) do
                crew.members[name].peril, crew.members[name].verge, crew.members[name].cornered = value, nil, nil
            end
        end
        local wide = crew.pace * crew.horizon * 2
        perils({ lead = crew.beat * 6, mid = wide, far = wide, mage = wide })
        bench.equal(hands.snare(crew, mage, crew.orders.mage), nil, "one beset mate is stunned in time one by one")
        perils({ lead = crew.beat * 6, mid = crew.beat * 6, far = wide, mage = wide })
        bench.equal((hands.snare(crew, mage, crew.orders.mage) or {}).spell, "만파지독", "the second would fall before its stuns")
        for id = 5, 8 do
            crew.mobs[id].marks = { ["만파지독"] = crew.now + 7000 }
        end
        bench.equal(hands.snare(crew, mage, crew.orders.mage), nil, "pinned mobs need no stun")
        for id = 5, 8 do
            crew.mobs[id].marks = { ["만파지독"] = crew.now - 1 }
        end
        for _, mob in pairs(crew.mobs) do
            mob.casts = nil
        end
        bench.equal(hands.snare(crew, mage, crew.orders.mage), nil, "the server still refuses a stun that ended a moment ago")
    end },
    { "a second striker takes the blast while the lead's blast cools, and the crew follows it while it herds", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local wing = bench.join(crew, "wing", "warrior4", 12, 10)
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.join(crew, "more", "poet4", 12, 13)
        roaring(crew, lead, wing)
        for oid = 1, 13 do
            bench.mob(crew, oid, 8 + oid % 5, 5 + oid // 5)
        end
        lead.ready["포효검황"] = crew.now + 1000000
        bench.ready(crew)
        bench.equal(crew.blaster, "wing", "the striker with a ready blast")
        assert(crew.blast ~= nil, "no blast planned")
        lead.ready["포효검황"] = 0
        bench.ready(crew)
        bench.equal(crew.blaster, "wing", "the herding striker keeps its blast when the lead's comes back")
    end },
    { "right after one blast lands the next striker owns the blast", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        local wing = bench.join(crew, "wing", "warrior4", 12, 10)
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.join(crew, "more", "poet4", 12, 13)
        roaring(crew, lead, wing)
        for oid = 1, 12 do
            bench.mob(crew, oid, 6 + oid % 10, 8 + oid // 10)
        end
        wing.ready["포효검황"] = crew.now + 1000000
        bench.ready(crew)
        bench.equal(crew.blaster, "lead", "the lead herds first")
        lead.ready["포효검황"] = crew.now + 180000
        wing.ready["포효검황"] = 0
        bench.ready(crew)
        bench.equal(crew.blaster, "wing", "the next striker owns the blast")
    end },
    { "a healer heals the hurt striker while mobs coming at it are far, and itself once they draw near", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        lead.hp = lead.max_hp - 200000
        mend.hp = 40000
        local mobs = {}
        for oid = 1, 5 do
            mobs[oid] = bench.mob(crew, oid, 7 + oid, 20, { dealt = { mend = 1 }, cursed = true })
        end
        local heals = {}
        for y = 20, 15, -1 do
            for _, mob in ipairs(mobs) do
                mob.y = y
            end
            bench.ready(crew)
            assert(mend.hp > crew.orders.mend.reserve and mend.hp < mend.due.hp, "short of what the coming mobs need, above the reserve")
            local action = hands.act(crew, mend, crew.orders.mend)
            if action ~= nil and action.kind == "cast" and action.target ~= nil then
                heals[#heals + 1] = action.target
            end
        end
        bench.equal(heals[1], "lead", "the striker while the mobs are far")
        bench.equal(heals[#heals], "mend", "itself as they draw near")
        local turned = false
        for _, target in ipairs(heals) do
            turned = turned or target == "mend"
            bench.equal(turned == false or target == "mend", true, "never back to the striker once turned")
        end
    end },
    { "a healer with a guard fills up only to last until its guard lands, never more than one without", function()
        local crew, _, mend = trio()
        local function due(guarded)
            bench.ready(crew)
            local order = crew.orders.mend
            local guard = order.guard
            order.guard = guarded and guard or nil
            local found = tactics.due(crew, mend, order, 0)
            order.guard = guard
            return found
        end
        bench.mob(crew, 1, 10, 17, { dealt = { mend = 1 } })
        bench.equal(due(true).hp, due(false).hp, "one mob: its heals outlast it, the guard changes nothing")
        bench.mob(crew, 2, 11, 17, { dealt = { mend = 1 } })
        bench.mob(crew, 3, 9, 17, { dealt = { mend = 1 } })
        local guarded, bare = due(true), due(false)
        bench.equal(guarded.hp < bare.hp, true, "three mobs: less hp with the guard")
    end },
    { "a blast is planned only once its own buff can be cast again, and kept while the cast buff is on its way", function()
        local function scene()
            local crew, lead, mend, more = trio()
            roaring(crew, lead)
            crew.ratios = { [crew.map] = 0.1 }
            for _, member in ipairs({ lead, mend, more }) do
                warded(crew, member)
            end
            lead.spells["진백호령"], mend.spells["파력무참"] = true, true
            scouted(crew)
            for id = 1, 3 do
                bench.mob(crew, id, 12, 8 + id, { damage = 100, dealt = { lead = 1 } })
            end
            return crew, lead
        end
        local crew, lead = scene()
        lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 9000, crew.now + 59000
        bench.ready(crew)
        bench.equal(crew.blast, nil, "no plan on what is left of an earlier buff")
        lead.buffs["진백호령"], lead.ready["진백호령"] = nil, nil
        bench.ready(crew)
        local plan = crew.blast
        bench.equal(plan ~= nil, true, "planned once the buff is ready")
        lead.ready["진백호령"] = crew.now + 60000
        bench.ready(crew)
        bench.equal(crew.blast, plan, "kept before the buff shows")
        crew.now = crew.now + crew.pace
        lead.buffs["진백호령"] = crew.now + 10000
        bench.ready(crew)
        bench.equal(crew.blast, plan, "kept under the buff")
        crew, lead = scene()
        bench.ready(crew)
        lead.ready["진백호령"] = crew.now + 60000
        bench.ready(crew)
        crew.now = crew.now + 2 * crew.beat + 1
        bench.ready(crew)
        bench.equal(crew.blast, nil, "dropped when the buff never came")
    end },
    { "a healer with a charge never drinks for its heals", function()
        local crew, lead, mend = trio()
        warded(crew, lead)
        warded(crew, mend)
        lead.hp = lead.max_hp // 2
        mend.stock["동동주"] = 10
        bench.mob(crew, 1, 10, 14)
        bench.ready(crew)
        local order = crew.orders.mend
        mend.mp = order.steady.mp // 2
        mend.buffs[order.guard.spell] = crew.now + 2000
        bench.ready(crew)
        local action = hands.act(crew, mend, order)
        bench.equal(action ~= nil and action.kind == "drink", false, "no drink while the charge is affordable")
    end },
    { "a striker leaves its own small heal to the healers mending it, and mends itself once none do", function()
        local crew = bench.crew(40, 40)
        local lead = bench.join(crew, "lead", "warrior4", 10, 10, { max_hp = 700000 })
        local mend = bench.join(crew, "mend", "poet4", 10, 13)
        lead.spells["하늘의기원"] = true
        lead.hp, lead.struck = lead.max_hp // 5, lead.max_hp // 60
        bench.ready(crew)
        assert(crew.orders.lead.balm ~= nil, "the self heal is known")
        local action = hands.run(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell == "하늘의기원", false, "the healer mends it")
        mend.dead = true
        bench.ready(crew)
        action = hands.run(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.spell, "하늘의기원", "alone, it mends itself")
    end },
    { "with no mob in sight a striker heals itself only when that beats its own rest and the healers beside it", function()
        local function pick(body, healer)
            local crew = bench.crew(40, 40)
            local lead = bench.join(crew, "lead", "warrior4", 10, 10, body)
            lead.spells = { ["하늘의기원"] = true, ["백열장"] = true }
            lead.struck = 548
            if healer ~= nil then
                local mend = bench.join(crew, "mend", "poet4", 10, 13, healer)
                if healer.spells ~= nil then
                    mend.spells = healer.spells
                end
            end
            bench.ready(crew)
            assert(crew.orders.lead.balm ~= nil, "the self heal is known")
            local action = hands.run(crew, lead, crew.orders.lead)
            return action ~= nil and action.spell or nil
        end
        local large = { max_hp = 1402400, hp = 1000000, max_mp = 3916, mp = 3916 }
        local mid   = { max_hp = 700000, hp = 500000, max_mp = 3916, mp = 3916 }
        local small = { max_hp = 4769, hp = 2000, max_mp = 994, mp = 500 }
        bench.equal(pick(large, {}) == "하늘의기원", false, "a drop in a large body beside a healer")
        bench.equal(pick(large) == "하늘의기원", false, "a drop in a large body alone")
        bench.equal(pick(mid, {}) == "하늘의기원", false, "the healer mends far more")
        bench.equal(pick(mid, { mp = 0 }), "하늘의기원", "the healer has no mana")
        bench.equal(pick(small), "하늘의기원", "a small body alone")
    end },
    { "a striker nobody mends better fills itself with the larger heal and keeps the small one for a scratch", function()
        local function pair(mate, change, other)
            local crew = bench.crew(40, 40)
            local body = { max_hp = 4769, hp = 2000, max_mp = 994, mp = 500, defense = -44, swing = 430, stock = { ["동동주"] = 500 } }
            local me   = bench.join(crew, "lead", "warrior4", 10, 10, body)
            me.spells  = { ["대지의기원"] = true, ["하늘의기원"] = true, ["백열장"] = true }
            for key, value in pairs(change or {}) do
                me[key] = value
            end
            if mate == "warrior" then
                local twin  = bench.join(crew, "mate", "warrior4", 10, 13,
                    { max_hp = 4769, hp = 4769, max_mp = 994, mp = 500, defense = -44, swing = 430, stock = { ["동동주"] = 500 } })
                twin.spells = { ["대지의기원"] = true, ["하늘의기원"] = true, ["백열장"] = true }
            elseif mate ~= nil then
                local other = bench.join(crew, "mate", "poet4", 10, 13, { max_hp = 3119, hp = 3119, max_mp = 2154, mp = 2154, stock = { ["동동주"] = 500 } })
                other.spells = { [mate] = true, ["공력증강"] = true }
            end
            bench.ready(crew)
            if other ~= nil then
                other(crew)
                bench.ready(crew)
            end
            local order  = crew.orders.lead
            local action = order.steady ~= nil and hands.remedy(crew, me, order) or nil
            return action ~= nil and (action.spell or action.item) or nil, crew, me
        end
        bench.equal(pair("warrior"), "하늘의기원", "beside a mate with the small heal")
        bench.equal(pair(nil), "하늘의기원", "alone")
        bench.equal(pair("warrior", { hp = 4769 - 60 }), "대지의기원", "a scratch")
        bench.equal(pair("warrior", { mp = 60 }), "동동주", "short of mana it drinks")
        bench.equal(pair("warrior", { mp = 60, stock = {} }), "대지의기원", "nothing to drink")
        bench.equal(pair("warrior", { max_mp = 100, mp = 100 }), "대지의기원", "a pool the larger one never fits")
        bench.equal(pair("구름의기원"), "대지의기원", "a poet mends better")
        bench.equal(pair("구름의기원", nil, function(crew)
            crew.members.mate.dead = true
        end), "하늘의기원", "the poet fell")
        local _, crew, me = pair("warrior", { mp = 60 })
        bench.equal(hands.act(crew, me, crew.orders.lead).kind, "drink", "its hands drink")
        me.mp = 120
        bench.equal(hands.act(crew, me, crew.orders.lead).spell, "하늘의기원", "and cast once the mana is there")
    end },
    { "a member swings at a mob the striker would hold only when that saves the striker an act, and a striker always", function()
        local function swung(name, swing, dealt)
            local crew = bench.crew(40, 40)
            bench.join(crew, "lead", "warrior4", 10, 10, { swing = 33000 })
            local more = bench.join(crew, "more", name, 10, 13, { swing = swing })
            bench.mob(crew, 1, 10, 14, { damage = 100, dealt = dealt })
            bench.ready(crew)
            more.casting = crew.now + crew.beat
            local action = hands.act(crew, more, crew.orders.more)
            return action ~= nil and action.kind or nil
        end
        bench.equal(swung("poet4", 10), nil, "a small swing takes no mob nobody holds")
        bench.equal(swung("poet4", 10, { lead = 1000000 }), nil, "nor touches one the striker holds")
        bench.equal(swung("poet4", 33000, { lead = 1000000 }), "swing", "a big one shortens the fight")
        bench.equal(swung("rogue4", 33000), "swing", "another striker swings at a loose mob")
        bench.equal(swung("poet4", 0), nil, "no swing that deals nothing")
    end },
    { "hits kept up until a held mob dies count when they take one act of the striker off it, and not otherwise", function()
        local crew = bench.crew(40, 40)
        bench.join(crew, "lead", "warrior35", 10, 10, { swing = 300 })
        local mend = bench.join(crew, "mend", "poet35", 10, 14)
        local mob  = bench.mob(crew, 1, 11, 10, { damage = 70, dealt = { lead = 100000 } })
        bench.ready(crew)
        local act   = crew.powers.lead.total * crew.beat
        local stake = hands.stake(crew, mend, crew.orders.mend)
        local spell = { shape = "one", damage = 320 }
        mob.hp      = act * 1.1
        bench.equal(hands.gain(crew, mend, spell, mob, stake), 320, "two acts become one")
        mob.hp = act * 1.9
        bench.equal(hands.gain(crew, mend, spell, mob, stake), 0, "still two acts")
        mob.hp = act * 8
        bench.equal(hands.gain(crew, mend, spell, mob, stake), 320, "over a long fight they add up to an act")
    end },
    { "a small area spell is kept for no mob the striker would hold, a big one is cast", function()
        local crew = bench.crew(40, 40)
        bench.join(crew, "lead", "warrior4", 10, 10, { swing = 33000 })
        local mage = bench.join(crew, "mage", "mage4", 10, 14, { swing = 1 })
        local mob  = bench.mob(crew, 1, 11, 10, { damage = 100 })
        bench.ready(crew)
        local stake = hands.stake(crew, mage, crew.orders.mage)
        local small = { shape = "one", damage = 1500 }
        bench.equal(hands.gain(crew, mage, small, mob, stake), 0, "small on a loose mob")
        mob.dealt = { lead = 1000000 }
        bench.equal(hands.gain(crew, mage, small, mob, stake), 0, "small on a held mob")
        mob.dealt = nil
        bench.equal(hands.gain(crew, mage, { shape = "one", damage = 1800000, delay = 7 }, mob, stake) > 0, true, "big on a loose mob")
        mob.hp = 1000
        bench.equal(hands.gain(crew, mage, small, mob, stake), 1000, "small that fells it")
    end },
    { "a striker swings first at the mob beside it whose death frees a boxed mate, ahead of the weakest", function()
        local crew = bench.crew()
        crew.field = bench.open(21, 21, { { 12, 9 }, { 13, 10 }, { 12, 11 } })
        local lead = bench.join(crew, "lead", "warrior35", 10, 10, { facing = 2 })
        bench.join(crew, "mend", "poet35", 12, 10)
        bench.mob(crew, 1, 11, 10, { hp = 900, max_hp = 1000 })
        bench.mob(crew, 2, 10, 11, { hp = 100, max_hp = 1000 })
        bench.ready(crew)
        lead.spells  = {}
        lead.casting = crew.now + 100000
        bench.ready(crew)
        local act = hands.run(crew, lead, crew.orders.lead)
        bench.equal(act.kind, "swing", "it swings")
        bench.equal(act.oid, 1, "at the mob that boxes the mate in, not the weaker one")
        crew.mobs[1].x = 10
        crew.mobs[1].y = 9
        bench.ready(crew)
        lead.swung = 0
        act        = hands.run(crew, lead, crew.orders.lead)
        bench.equal(act.oid, 2, "with nobody boxed the weakest as before")
    end },
    { "the cross spell is cast between two mobs and never on one alone", function()
        local function scene(second, hp)
            local crew = bench.crew()
            bench.join(crew, "a", "mage99", 8, 10)
            local me = bench.join(crew, "b", "mage99", 13, 10)
            bench.mob(crew, 1, 13, 9, { hp = hp, max_hp = 20000, damage = 300, period = 1000, acted = crew.now, marks = { ["마비"] = crew.now + 20000 } })
            if second then
                bench.mob(crew, 2, 13, 11, { hp = hp, max_hp = 20000, damage = 300, period = 1000, acted = crew.now, marks = { ["마비"] = crew.now + 20000 } })
            end
            bench.ready(crew)
            me.ready["헬파이어"] = crew.now + 60000
            for _, name in ipairs({ "마비", "저주", "중독", "보호", "무장" }) do
                me.spells[name] = nil
            end
            crew.assigned = nil
            bench.ready(crew)
            return hands.run(crew, me, crew.orders.b)
        end
        local act = scene(true, 20000)
        bench.equal(act ~= nil and act.spell, "극진화열참주'첨", "two mobs beside it")
        act = scene(false, 20000)
        bench.equal(act ~= nil and act.spell, "극진화열참주", "one mob: the single spell")
        act = scene(false, 1000)
        bench.equal(act ~= nil and act.spell ~= "극진화열참주'첨", true, "one weak mob that either spell kills: never the cross spell")
    end },
    { "a vault whose first free landing is a warp tile is not made, since the leap would land on it and never be carried over", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mate", "poet4", 12, 10)
        bench.mob(crew, 1, 11, 10, { damage = 100 })
        bench.ready(crew)
        local over   = crew.mobs[1]
        local face   = field.toward(lead.x, lead.y, over.x, over.y)
        local tx, ty = hands.landing(crew, lead, over, face)
        bench.equal(tx ~= nil and (tx ~= 12 or ty ~= 10), true, "the tile behind is held, a side tile is landed on")
        local key         = ty * crew.field.width + tx
        crew.field.warped = string.rep("\0", key) .. "\1" .. string.rep("\0", crew.field.width * crew.field.height - key - 1)
        bench.equal(hands.landing(crew, lead, over, face), nil, "the side tile is a warp")
    end },
    { "a bolt is weighed against itself on the mobs in sight, whatever their defence", function()
        for _, profile in ipairs({ "warrior35", "rogue35" }) do
            for _, defense in ipairs({ 20, 0, -10, -50, -95 }) do
                local crew  = bench.crew()
                local me    = bench.join(crew, "me", profile, 10, 10)
                local mob   = bench.mob(crew, 1, 13, 10, { hp = 8000, max_hp = 8000, damage = 10 })
                mob.defense = defense
                bench.ready(crew)
                local act = hands.conjure(crew, me, crew.orders.me, 0, 0)
                bench.equal(act ~= nil and act().spell, "백열장", string.format("%s against %d", profile, defense))
            end
        end
    end },
    { "a mob one bolt kills is worth the bolt, whatever its defence", function()
        for _, defense in ipairs({ 75, 0, -10 }) do
            for _, hp in ipairs({ 40, 200, 300 }) do
                local crew  = bench.crew()
                local me    = bench.join(crew, "me", "warrior35", 10, 10)
                local mob   = bench.mob(crew, 1, 13, 10, { hp = hp, max_hp = 8000, damage = 10 })
                mob.defense = defense
                bench.ready(crew)
                local act = hands.conjure(crew, me, crew.orders.me, 0, 0)
                bench.equal(act ~= nil and act().spell, "백열장", string.format("hp %d defence %d", hp, defense))
            end
        end
    end },
    { "mobs of unlike defence in sight do not hold the bolt back", function()
        local crew   = bench.crew()
        local me     = bench.join(crew, "me", "warrior35", 10, 10)
        local hard   = bench.mob(crew, 1, 12, 10, { hp = 8000, max_hp = 8000, damage = 10 })
        local soft   = bench.mob(crew, 2, 13, 11, { hp = 8000, max_hp = 8000, damage = 10 })
        hard.defense = -50
        soft.defense = -10
        bench.ready(crew)
        local act = hands.conjure(crew, me, crew.orders.me, 0, 0)
        bench.equal(act ~= nil and act().spell, "백열장", "cast")
    end },
    { "a better strike still keeps the bolt unused", function()
        for _, defense in ipairs({ 0, -50 }) do
            local crew  = bench.crew()
            local me    = bench.join(crew, "me", "warrior63", 10, 10)
            local mob   = bench.mob(crew, 1, 13, 10, { hp = 8000, max_hp = 8000, damage = 10 })
            mob.defense = defense
            bench.ready(crew)
            bench.equal(hands.conjure(crew, me, crew.orders.me, 0, 0), nil, "no bolt")
        end
    end },
    { "the mana kept for healing is never more than can be cast in the window, and a bot short of it drinks", function()
        local crew = bench.crew()
        local me = bench.join(crew, "me", "warrior35", 10, 10)
        me.spells["대지의기원"] = 0
        me.max_mp = 994
        me.mp = 994
        me.stock = { ["동동주"] = 50 }
        for index, at in ipairs({ { 11, 10 }, { 9, 10 }, { 10, 9 }, { 10, 11 } }) do
            bench.mob(crew, index, at[1], at[2], { hp = 8000, max_hp = 8000, damage = 900, period = 1000 })
        end
        bench.ready(crew)
        crew.tempo  = 1000
        local order = crew.orders.me
        local most  = order.steady.mp * (crew.pace * crew.horizon // crew.beat)
        bench.equal(hands.spare(crew, me, order), most, "as many heals as fit in the window")
        bench.equal(hands.thirst(crew, me, order), nil, "enough for a bolt over the kept mana")
        me.mp = most
        bench.equal((hands.thirst(crew, me, order) or {}).kind, "drink", "short of a bolt over the kept mana")
        me.stock["동동주"] = 0
        bench.equal(hands.thirst(crew, me, order), nil, "nothing to drink")
    end },
    { "before a drain blast the mages share out the curses of the mobs only the curse lets it fell, unless another blast follows at once", function()
        local function pack(mates, hp)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "mage4", 10, 10)
            for index = 1, mates do
                bench.join(crew, "mate" .. index, "mage4", 10, 10 + index)
            end
            for index, at in ipairs({ { 6, 6 }, { 7, 6 }, { 8, 6 }, { 9, 6 } }) do
                bench.mob(crew, index, at[1], at[2], { damage = 10, hp = hp, max_hp = hp, defense = -70 })
            end
            bench.ready(crew)
            crew.blast   = { spell = "지폭지술", mp = 30, reach = { x = 8, y = 7 }, fire = true, drain = true, mana = lead.max_mp, held = 4 }
            crew.blaster = "lead"
            crew.firing  = true
            for _, member in pairs(crew.members) do
                warded(crew, member)
                member.ready["폭류유성"] = crew.now + 200000
                member.ready["지폭지술"] = member ~= lead and crew.now + 200000 or nil
            end
            return crew, lead
        end
        local crew, lead = pack(0, 1000000)
        local order      = crew.orders.lead
        local rents      = hands.rents(crew, lead.max_mp)
        bench.equal(rents ~= nil and rents.mobs[1] ~= nil and rents.mobs[4] ~= nil, true, "the four it would leave alive")
        for _ = 1, 4 do
            bench.equal(hands.burst(crew, lead, order).spell, "저주", "cursed first")
        end
        bench.equal(hands.burst(crew, lead, order).spell ~= "저주", true, "each mob once")
        crew.now = crew.now + 10 * crew.beat
        bench.equal(hands.burst(crew, lead, order).spell ~= "저주", true, "a curse that did not take never holds the blast again")
        crew, lead = pack(0, 1000000)
        bench.equal(hands.burst(crew, lead, crew.orders.lead, true).spell ~= "저주", true, "fired at once against a blow")
        crew, lead = pack(0, 500000)
        bench.equal(hands.rents(crew, lead.max_mp), nil, "mobs it fells bare")
        crew, lead = pack(0, 5000000)
        bench.equal(hands.rents(crew, lead.max_mp), nil, "mobs the curse does not let it fell")
        crew, lead = pack(1, 1000000)
        local first, second = hands.burst(crew, lead, crew.orders.lead), hands.act(crew, crew.members.mate1, crew.orders.mate1)
        bench.equal(first.spell, "저주", "the owner's share")
        bench.equal(second ~= nil and second.spell, "저주", "the mate's share in the same beat")
        bench.equal(first.prey ~= second.prey, true, "never the same mob")
        crew, lead = pack(1, 1000000)
        crew.members.mate1.ready["지폭지술"] = nil
        bench.equal(hands.rents(crew, lead.max_mp), nil, "the mate's blast fells what is left sooner")
    end },
    { "mana is topped up before a drain blast only by what it adds to the blast, though nothing strikes the caster", function()
        local function scene(mana, y)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "mage4", 10, 10)
            for index = 1, 4 do
                bench.mob(crew, index, 6 + index, y, { damage = 10, hp = 5000000, max_hp = 5000000 })
            end
            bench.ready(crew)
            warded(crew, lead)
            for _, mob in pairs(crew.mobs) do
                mob.cursed = true
            end
            lead.mp      = mana(lead.max_mp)
            crew.blast   = { spell = "지폭지술", mp = 30, reach = { x = 8, y = 7 }, fire = true, drain = true, mana = lead.max_mp, held = y > 2 and 4 or 0 }
            crew.blaster = "lead"
            crew.firing  = true
            return hands.burst(crew, lead, crew.orders.lead) or {}
        end
        local function spent(most) return most - 30 end
        local function half(most) return most // 2 end
        bench.equal(scene(spent, 6).spell, "지폭지술", "what a charge leaves short adds nothing: it goes out")
        bench.equal(scene(half, 6).spell, "공력증강", "half the mana is worth a charge")
        bench.equal(scene(half, 1).spell, nil, "no mob in reach is worth none")
    end },
    { "the curses before a strike blast are counted by the same damage, its buffs included", function()
        local function pack(hp)
            local crew = bench.crew()
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            for index = 1, 3 do
                bench.join(crew, "mend" .. index, "poet4", 10 + index, 13)
            end
            lead.spells["진백호령"] = true
            for index, at in ipairs({ { 8, 10 }, { 9, 9 }, { 11, 9 }, { 12, 10 } }) do
                bench.mob(crew, index, at[1], at[2], { damage = 10, hp = hp, max_hp = hp, defense = -70 })
            end
            bench.ready(crew)
            crew.blast   = { spell = "혈겁만파", mp = 600, reach = { x = 6, y = 5 }, physical = true, mana = lead.mp, held = 4 }
            crew.blaster = "lead"
            crew.firing  = false
            for _, blast in ipairs(crew.orders.lead.blasts) do
                lead.ready[blast.spell] = crew.now + 200000
            end
            return crew, lead
        end
        local crew, lead = pack(1)
        local bare       = tactics.harm(crew, crew.mobs[1], lead.hp * 3 // 4, "혈겁만파")
        crew, lead       = pack(math.floor(bare * 1.2))
        bench.equal(hands.rents(crew, lead.mp), nil, "its buff fells them bare")
        crew, lead = pack(math.floor(bare * 1.8))
        local rents = hands.rents(crew, lead.mp)
        bench.equal(rents ~= nil and rents.mobs[1] ~= nil, true, "the buff alone falls short, the curse makes up for it")
        crew.firing = true
        bench.equal(hands.rents(crew, lead.mp), nil, "no curse lands before a blast that goes at once")
        crew, lead = pack(bare * 10)
        bench.equal(hands.rents(crew, lead.mp), nil, "out of reach even cursed")
    end },
    { "a low level mage fills its health between spells and never charges down to the floor", function()
        local function fight(hp, damage)
            local crew = bench.crew(21, 21)
            local me   = novice(crew, hp)
            for oid, spot in ipairs({ { 10, 9 }, { 11, 10 }, { 10, 11 } }) do
                bench.mob(crew, oid, spot[1], spot[2], { damage = damage, hp = 60000, max_hp = 60000, period = 1000, acted = crew.now - oid * 250, aims = "me", dealt = { me = 1 } })
            end
            return crew, me
        end
        local crew, me = fight(1788, 60)
        bench.ready(crew)
        local least, strikes = math.huge, 0
        for _ = 1, 40 do
            crew.now = crew.now + crew.beat
            for _, mob in pairs(crew.mobs) do
                while crew.now >= mob.acted + mob.period do
                    mob.acted = mob.acted + mob.period
                    me.hp     = math.max(0, me.hp - tactics.bear(crew, me, mob.damage))
                end
            end
            bench.ready(crew)
            local order = crew.orders.me
            local act   = hands.run(crew, me, order)
            if act ~= nil and act.kind == "cast" then
                if act.spell == order.charge.spell then
                    me.hp, me.mp = math.max(math.min(order.charge.floor, me.hp), me.hp - order.charge.cost), me.max_mp
                    least        = math.min(least, me.hp)
                elseif act.spell == order.steady.spell then
                    me.hp, me.mp = math.min(me.max_hp, me.hp + tactics.amount(order.steady.hp, me)), me.mp - order.steady.mp
                else
                    strikes = strikes + 1
                    me.mp   = me.mp - 330
                end
            end
        end
        bench.equal(least < math.huge, true, "it charges")
        bench.equal(least > 3 * 60 * 1.5, true, "every charge leaves more than the blows about to come: " .. least)
        bench.equal(strikes > 10, true, "it still fights: " .. strikes)
    end },
    { "a mage keeps attacking when no mob can reach it before the charge", function()
        local crew = bench.crew(21, 21)
        local me   = novice(crew, 900)
        bench.mob(crew, 1, 10, 3, { damage = 60, hp = 60000, max_hp = 60000, period = 60000, acted = crew.now, aims = "me", dealt = { me = 1 } })
        bench.ready(crew)
        bench.equal(hands.scheme(crew, me, crew.orders.me, false, { false }), nil, "nothing to fear")
    end },
    { "a mage out of reach heals first when its health keeps it from striking several mobs together", function()
        local function chosen(hp, spots, damage)
            local crew = bench.crew(21, 21)
            local me   = novice(crew, hp)
            for oid, spot in ipairs(spots) do
                bench.mob(crew, oid, spot[1], spot[2], { damage = damage, hp = 60000, max_hp = 60000, period = 1000, acted = crew.now - oid * 250 })
            end
            bench.ready(crew)
            local act = hands.scheme(crew, me, crew.orders.me, false, { false })
            return act ~= nil and act.spell or nil
        end
        local crowd = { { 14, 9 }, { 15, 10 }, { 14, 11 } }
        bench.equal(chosen(300, crowd, 60), "구름의기원", "several mobs and little health")
        bench.equal(chosen(1788, crowd, 60), nil, "full health")
        bench.equal(chosen(300, { { 15, 10 } }, 60), nil, "one mob is no reason to go near")
        bench.equal(chosen(300, crowd, 150), nil, "nor are blows it cannot keep up with")
    end },
    { "a healer whose health is far below the cost of a charge charges without healing first", function()
        local crew = bench.crew(21, 21)
        local me   = bench.join(crew, "me", "poet4", 10, 10)
        bench.join(crew, "pal", "poet4", 10, 13)
        me.spells["지진"] = true
        me.hp, me.mp = 300000, 11000
        bench.mob(crew, 1, 10, 9, { damage = 28310, period = 1000, aims = "me", dealt = { me = 1 } })
        bench.ready(crew)
        bench.equal(hands.earning(crew, me, crew.orders.me) > 0, true, "it can attack")
        bench.equal(hands.scheme(crew, me, crew.orders.me, true, { crew.now }), nil, "healing would be lost to the charge")
    end },
    { "a mage with mana for its heals alone casts them instead of a strike planned before them", function()
        local crew = bench.crew(21, 21)
        local me   = novice(crew, 770)
        me.mp      = 284
        for oid, spot in ipairs({ { 10, 9 }, { 11, 10 } }) do
            bench.mob(crew, oid, spot[1], spot[2], { damage = 122, hp = 6000, max_hp = 6300, period = 1100, acted = crew.now - oid * 300, aims = "me", dealt = { me = 1 } })
        end
        bench.ready(crew)
        local act = hands.scheme(crew, me, crew.orders.me, false, { false })
        bench.equal(act ~= nil and act.spell, "구름의기원", "heals")
    end },
    { "a resist to one spell leaves the other spells of its kind", function()
        local crew        = bench.crew()
        local mob         = bench.mob(crew, 1, 10, 9)
        mob.spell_resists = { ["마비"] = 1 }
        bench.equal(tactics.grips(crew, mob, "마비"), 0, "never")
        bench.equal(tactics.grips(crew, mob, "만파지독"), 1, "always")
        mob.resists = { PARALYSIS = 0.5 }
        bench.equal(tactics.grips(crew, mob, "만파지독"), 0.5, "by its kind")
        mob.spell_resists = { ["만파지독"] = 0.5 }
        bench.equal(tactics.grips(crew, mob, "만파지독"), 0.25, "both")
    end },
    { "a boxed mage counts on a paralysis only while a mob beside it yields to one", function()
        local function flees(change, more)
            local crew = bench.crew(21, 21, { { 9, 10 }, { 10, 11 }, more and { 20, 20 } or { 11, 10 } })
            local lead = bench.join(crew, "lead", "mage4", 10, 10, { hp = 100 })
            for oid, at in ipairs({ { 10, 9 }, more and { 11, 10 } or nil }) do
                local mob = bench.mob(crew, oid, at[1], at[2], { aims = "lead", damage = 5000000, acted = crew.now - 750 })
                for key, value in pairs(change[oid] or change[1]) do
                    mob[key] = value
                end
            end
            bench.ready(crew)
            return tactics.flees(crew, lead, crew.orders.lead)
        end
        local never, single = { resists = { PARALYSIS = 1 } }, { spell_resists = { ["마비"] = 1 } }
        bench.equal(flees({ {} }), false, "held")
        bench.equal(flees({ never }), true, "nothing holds it")
        bench.equal(flees({ single }), false, "the area one still does")
        bench.equal(flees({ never }, true), true, "neither of two")
        bench.equal(flees({ never, {} }, true), false, "one of two")
    end },
    { "a kill is timed with a paralysis for the mobs that yield to one", function()
        local function busy(change)
            local crew = bench.crew(40, 40)
            local mage = bench.join(crew, "mage", "mage4", 10, 10)
            for oid = 1, 4 do
                local mob = bench.mob(crew, oid, 10 + oid, 12, { aims = "mage" })
                for key, value in pairs(oid <= 2 and change or {}) do
                    mob[key] = value
                end
            end
            bench.ready(crew)
            local stake = hands.stake(crew, mage, crew.orders.mage)
            hands.gain(crew, mage, { shape = "one", damage = 1800000, delay = 7 }, crew.mobs[1], stake)
            return stake.busy, crew.beat
        end
        local whole, beat = busy({})
        bench.equal(math.floor(whole - busy({ spell_resists = { ["마비"] = 1 } }) + 0.5), math.floor(beat / 2 + 0.5), "half the mobs")
        bench.equal(busy({ spell_resists = { ["만파지독"] = 1 } }), whole, "the area one is not counted")
    end },
}
