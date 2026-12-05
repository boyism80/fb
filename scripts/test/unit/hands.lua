local bench   = require("test.bench")
local hands   = require("crew.hands")
local tactics = require("crew.tactics")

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

return {
    { "a hurt member with no role of its own is still healed", function()
        local crew, lead, mend, more = trio()
        local idle                   = bench.join(crew, "idle", "poet4", 11, 12, { spells = {} })
        for _, member in ipairs({ lead, mend, more, idle }) do
            warded(crew, member)
        end
        idle.hp = idle.max_hp // 2
        bench.mob(crew, 1, 10, 5)
        bench.ready(crew)
        bench.equal(crew.orders.idle, nil, "no order")
        local action = hands.run(crew, mend, crew.orders.mend)
        bench.equal(action ~= nil and action.target, "idle", "healed")
    end },
    { "no mob beside the striker: nothing to do", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 10, 5)
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "action")
    end },
    { "a mob on a tile nobody walks onto, a door, is still struck", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        crew.field.open[10 * crew.field.width + 11] = false
        local action                                = hands.strike(crew, lead, crew.orders.lead)
        bench.equal(action ~= nil and action.oid, 1, "target")
        bench.equal(action ~= nil and action.face, 2, "facing")
    end },
    { "a mob beside a healthy striker: the strike, facing it", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        local action = hands.strike(crew, lead, crew.orders.lead)
        bench.equal(action.kind, "cast", "kind")
        bench.equal(action.spell, "백호참", "spell")
        bench.equal(action.face, 2, "face")
    end },
    { "a striker too low to pay for the strike swings", function()
        local crew, lead = trio({ hp = 20000 })
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead).kind, "swing", "kind")
    end },
    { "a striker without mana drinks before the strike", function()
        local crew, lead = trio({ mp = 0, stock = { ["동동주"] = 5 } })
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        local action = hands.strike(crew, lead, crew.orders.lead)
        bench.equal(action.kind, "drink", "kind")
    end },
    { "a striker whose healers are all dead swings and keeps its hp", function()
        local crew, lead, mend, more = trio()
        mend.dead, more.dead         = true, true
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(crew.orders.lead.bereft, true, "bereft")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).kind, "swing", "kind")
    end },
    { "a striker that never had a healer still strikes", function()
        local crew = bench.crew()
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(crew.orders.lead.bereft, false, "bereft")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).kind, "cast", "kind")
    end },
    { "of two mobs beside the striker the weaker is struck", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 11, 10)
        bench.mob(crew, 2, 9, 10, { hp = 500000 })
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead).oid, 2, "oid")
    end },
    { "a healer with a mob beside it casts its guard first", function()
        local crew, _, mend = trio()
        bench.mob(crew, 1, 10, 14)
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "금강불체", "spell")
    end },
    { "a ward missing on the lead is laid before healing", function()
        local crew, lead, mend = trio({ hp = 700000 })
        bench.ready(crew)
        local action = hands.tend(crew, mend, crew.orders.mend)
        assert(action.spell == "보호" or action.spell == "무장", "got " .. tostring(action.spell))
        bench.equal(action.target, "lead", "target")
        bench.equal(lead.booning[action.spell] > crew.now, true, "claim")
    end },
    { "two healers do not lay the same ward at once", function()
        local crew, _, mend, more = trio()
        bench.ready(crew)
        local first  = hands.tend(crew, mend, crew.orders.mend)
        local second = hands.tend(crew, more, crew.orders.more)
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
                local action                             = hands.tend(crew, healer, crew.orders[healer.name])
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
        local action = hands.tend(crew, mend, crew.orders.mend)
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
        crew.burst   = "mend"
        local action = hands.tend(crew, mend, crew.orders.mend)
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
        local action = hands.tend(crew, mend, crew.orders.mend)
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
        bench.equal(hands.tend(crew, mend, crew.orders.mend).target, "lead", "target")
        bench.equal(hands.tend(crew, more, crew.orders.more).target, "lead", "partner covers the lead")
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
        bench.equal(hands.tend(crew, mend, crew.orders.mend).target, "more", "target")
        more.hp = crew.orders.more.reserve + 1
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).target, "more", "healed with nothing else to do")
        lead.hp = lead.max_hp // 2
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).target, "lead", "the striker comes first again")
    end },
    { "a healer with nothing to mend curses the mob nearest the striker before it is reached", function()
        local crew, lead, mend, more = trio()
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 13, 9)
        bench.mob(crew, 2, 10, 8)
        bench.ready(crew)
        local action = hands.tend(crew, mend, crew.orders.mend)
        bench.equal(action.spell, "혼마술", "spell")
        bench.equal(action.prey, 2, "nearest the striker")
        bench.equal(hands.tend(crew, more, crew.orders.more).prey, 1, "the next one")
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
                local action = hands.tend(crew, healer, crew.orders[healer.name])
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
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "혼마술", "hurt striker with hp to spare")
        lead.hp = crew.orders.lead.reserve
        bench.ready(crew)
        local action = hands.tend(crew, mend, crew.orders.mend)
        assert(action.spell ~= "혼마술", "cursed with none to spare")
        bench.equal(action.target, "lead", "target")
    end },
    { "the big heal goes out once the lead misses all of what it gives, and not before", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        mend.mp = mend.max_mp // 3
        bench.ready(crew)
        crew.burst = "mend"
        lead.hp    = lead.max_hp - mend.mp * 3 // 2
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "백호의희원", "none of it spills")
        lead.hp = lead.hp + 1
        local action = hands.tend(crew, mend, crew.orders.mend)
        assert(action == nil or action.spell ~= "백호의희원", "it would spill over the bar")
    end },
    { "a striker with a ranged attack draws each mob once and none it has struck", function()
        local crew, lead = trio()
        lead.spells["백열장"] = true
        tactics.assign(crew)
        bench.mob(crew, 1, 11, 10)
        bench.mob(crew, 2, 14, 10)
        bench.mob(crew, 3, 10, 15)
        bench.ready(crew)
        local first = hands.strike(crew, lead, crew.orders.lead)
        bench.equal(first.spell, "백열장", "spell")
        bench.equal(first.prey, 2, "nearest far mob")
        local second = hands.strike(crew, lead, crew.orders.lead)
        bench.equal(second.prey, 3, "next far mob")
        local third = hands.strike(crew, lead, crew.orders.lead)
        bench.equal(third.oid, 1, "strikes the mob beside it")
        crew.mobs[1].x = 13
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "struck mob drawn again")
    end },
    { "what each member dealt to a mob is kept, the most holds it, and the striker draws only a mob nobody holds", function()
        local crew, lead, mend = trio()
        local tactics = require("crew.tactics")
        lead.spells["백열장"] = true
        bench.mob(crew, 1, 15, 10)
        bench.mob(crew, 2, 10, 15)
        bench.ready(crew)
        bench.equal(tactics.aggro(crew, 1), nil, "nobody yet")
        tactics.deal(crew, 1, mend, 500)
        bench.equal(tactics.aggro(crew, 1), "mend", "the one that dealt")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).prey, 2, "the striker draws the other one")
        bench.equal(crew.dealt[2].lead > 0, true, "and what it dealt is kept")
        tactics.deal(crew, 1, lead, 600)
        bench.equal(tactics.aggro(crew, 1), "lead", "the most damage holds it")
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "nothing left to draw")
    end },
    { "healers lay the aura in turn: one at a time, the next only once the first is off and cooling", function()
        local crew, lead, mend, more = trio()
        mend.spells["파력무참"], more.spells["파력무참"] = true, true
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 11, 10)
        crew.mobs[1].cursed = true
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "파력무참", "first healer")
        assert((hands.tend(crew, more, crew.orders.more) or {}).spell ~= "파력무참", "second healer cast with the first")
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        bench.ready(crew)
        assert((hands.tend(crew, more, crew.orders.more) or {}).spell ~= "파력무참", "second aura over the first")
        mend.buffs["파력무참"] = nil
        bench.ready(crew)
        assert((hands.tend(crew, mend, crew.orders.mend) or {}).spell ~= "파력무참", "cast while cooling")
        more.x, more.y = 12, 12
        bench.ready(crew)
        bench.equal(hands.tend(crew, more, crew.orders.more).spell, "파력무참", "second healer once the first is off")
    end },
    { "the aura waits for a mob beside the striker and for the striker to be within its reach", function()
        local crew, lead, mend, more = trio()
        mend.spells["파력무참"] = true
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        bench.mob(crew, 1, 14, 10)
        crew.mobs[1].cursed = true
        bench.ready(crew)
        local action = hands.tend(crew, mend, crew.orders.mend)
        assert(action == nil or action.spell ~= "파력무참", "cast with no mob beside the striker")
        crew.mobs[1].x = 11
        mend.y         = 14
        bench.ready(crew)
        action = hands.tend(crew, mend, crew.orders.mend)
        assert(action == nil or action.spell ~= "파력무참", "cast out of reach of the striker")
        mend.y = 13
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "파력무참", "in reach with a mob beside the striker")
    end },
    { "a striker raises its skill damage before it strikes", function()
        local crew, lead = trio()
        lead.spells["진백호령"] = true
        bench.mob(crew, 1, 11, 10)
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "진백호령", "buff first")
        lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "백호참", "then the strike")
        lead.buffs["진백호령"] = nil
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "백호참", "no buff while cooling")
    end },
    { "before the blast the striker walks to the tile that holds the most mobs, for no longer than that walk takes", function()
        local crew, lead, mend, more = trio()
        crew.catch                   = 1
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        bench.mob(crew, 1, 12, 9, { damage = 100 })
        bench.ready(crew)
        local reach = crew.blast.reach
        for id = 2, 4 do
            bench.mob(crew, id, 10 + reach.x + 2, 8 + id, { damage = 100 })
        end
        for id = 1, 4 do
            crew.dealt[id] = { lead = 1 }
        end
        for index in ipairs(require("crew.field").posts(crew.field)) do
            crew.scouted[index] = crew.now + 1
        end
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "fires")
        bench.equal(crew.blast.held, 1, "one in reach where it stands")
        bench.equal(crew.blast.spot ~= nil and crew.blast.spot.x, 12, "two steps toward the pack reach all four")
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "not cast before it is there")
        bench.equal(require("crew.legs").run(crew, lead, crew.orders.lead), 2, "walks there")
        crew.now = crew.now + crew.brave * crew.pace
        bench.ready(crew)
        bench.equal(crew.blast.spot, nil, "the walk is given up after the time it should take")
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "the pack one step outside is still worth the wait")
        for id = 2, 4 do
            crew.mobs[id].period = 100000
        end
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "포효검황", "and the blast is cast where it stands")
    end },
    { "a hurt striker holds its blast while the healing outruns the blows and the wait pays, and no longer than the healing should take", function()
        local crew, lead, mend, more = trio()
        crew.catch                   = 2
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        for id = 1, 3 do
            bench.mob(crew, id, 13, 8 + id, { damage = 100 })
        end
        bench.ready(crew)
        for id = 1, 3 do
            crew.dealt[id] = { lead = 1 }
        end
        for index in ipairs(require("crew.field").posts(crew.field)) do
            crew.scouted[index] = crew.now + 1
        end
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
        bench.ready(crew)
        bench.equal(crew.blast.heal, nil, "nothing to wait for at full health")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "포효검황", "cast at full health")
        lead.hp = lead.max_hp // 5
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "still firing")
        bench.equal(crew.blast.heal, true, "waits for the healing")
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "not cast while hurt")
        local beside = bench.mob(crew, 4, 11, 10, { damage = 100000000 })
        crew.dealt[4] = { lead = 1 }
        bench.ready(crew)
        bench.equal(crew.blast.heal, nil, "blows that outrun the healing end the wait")
        crew.mobs[beside.oid] = nil
        crew.now              = crew.blast.due
        bench.ready(crew)
        bench.equal(crew.blast.heal, false, "the wait ends when the healing should have filled it")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "포효검황", "cast")
    end },
    { "at the end of the gathering a catch under half the usual one is not worth the blast", function()
        local crew, lead, mend, more = trio()
        bench.equal(crew.catch, 10, "a blast is for ten mobs at least")
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        bench.mob(crew, 1, 11, 10, { damage = 100 })
        bench.ready(crew)
        crew.dealt[1] = { lead = 1 }
        for index in ipairs(require("crew.field").posts(crew.field)) do
            crew.scouted[index] = crew.now + 1
        end
        bench.ready(crew)
        bench.equal(crew.blast, nil, "under ten in sight: no plan")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "백호참", "and the striker fights on")
        crew.catch, crew.blasted = 1, { sum = 40, count = 2 }
        bench.ready(crew)
        bench.equal(crew.blast, nil, "nor under half the usual catch when that is more")
        crew.blasted = { sum = 2, count = 2 }
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.fire, true, "the usual catch is fired on")
    end },
    { "the blast is gathered for, then cast under both buffs, and the buffs are kept for it", function()
        local crew, lead, mend, more = trio()
        crew.catch                   = 2
        for _, member in ipairs({ lead, mend, more }) do
            warded(crew, member)
        end
        lead.spells["진백호령"], lead.spells["백열장"], mend.spells["파력무참"] = true, true, true
        bench.mob(crew, 1, 11, 10, { damage = 100 })
        bench.mob(crew, 2, 15, 10, { damage = 100 })
        bench.ready(crew)
        bench.equal(crew.blast ~= nil and crew.blast.spell, "포효검황", "planned")
        bench.equal(crew.blast.fire, false, "gathering")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "백열장", "draws a mob that is not drawn yet")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "백열장", "and the next")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).kind, "swing", "no strike that costs hp while gathering")
        for id, tile in ipairs({ { 9, 10 }, { 10, 9 }, { 10, 11 } }) do
            bench.mob(crew, 10 + id, tile[1], tile[2], { damage = 100 })
        end
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "shut in with at least half the usual catch: fires at once")
        crew.blast.fire, crew.blasted = false, { sum = 40, count = 2 }
        bench.ready(crew)
        bench.equal(crew.blast, nil, "shut in with less than half the usual catch: the plan is dropped")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "백호참", "and the striker fights on")
        crew.blasted = nil
        for id = 11, 13 do
            crew.mobs[id] = nil
        end
        bench.ready(crew)
        crew.blast.fire = false
        bench.ready(crew)
        bench.equal(crew.blast.fire, false, "still gathering once free")
        crew.blasted = { sum = 40, count = 2 }
        bench.ready(crew)
        bench.equal(crew.blast, nil, "under half the usual catch in sight: no plan")
        crew.blasted = nil
        bench.ready(crew)
        local at = crew.now
        crew.now = at + math.max(crew.beat, (lead.max_hp // 2) / crew.orders.lead.cure) + 1
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "the count has not grown for as long as healing a blast takes, none coming and none left to draw: fires where it stands")
        crew.now, crew.blast.fire = at, false
        lead.cornered             = 2
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "with no clean way out it fires as when shut in")
        lead.cornered, crew.blast.fire = nil, false
        bench.ready(crew)
        bench.equal(crew.blast.fire, false, "gathering again")
        for index in ipairs(require("crew.field").posts(crew.field)) do
            crew.scouted[index] = crew.now + 1
        end
        bench.ready(crew)
        bench.equal(crew.blast.fire, true, "with no floor onward: fires once every post was walked and no mob in sight is left to draw")
        bench.equal(crew.firing, true, "the crew knows")
        lead.x, lead.y = 10, 12
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "파력무참", "the healer swells first")
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "the striker waits for it")
        mend.buffs["파력무참"], mend.ready["파력무참"] = crew.now + 45000, crew.now + 120000
        bench.ready(crew)
        crew.mobs[2].x, crew.mobs[2].aims = 10 + crew.blast.reach.x + 1, "lead"
        bench.ready(crew)
        bench.equal(crew.blast.ripe, false, "a drawn mob one step outside is worth the wait")
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "so the buff is held")
        crew.mobs[2].x = 10 + crew.blast.reach.x + 40
        bench.ready(crew)
        bench.equal(crew.blast.ripe, true, "but not one whose walk costs more than it adds")
        crew.mobs[2].x = 15
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "진백호령", "then its own buff")
        lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 10000, crew.now + 60000
        bench.ready(crew)
        local action = hands.strike(crew, lead, crew.orders.lead)
        bench.equal(action.spell, "포효검황", "then the blast")
        bench.equal(action.count, 2, "on both")
        lead.ready["포효검황"], lead.buffs["진백호령"], lead.ready["진백호령"] = crew.now + 50000, nil, nil
        lead.ready["혈겁만파"] = crew.now + 50000
        lead.x, lead.y = 10, 10
        bench.ready(crew)
        bench.equal(crew.blast, nil, "no plan while the blast cools")
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "백호참", "the buff is kept for a blast due within its cooldown")
        mend.buffs["파력무참"], mend.ready["파력무참"] = nil, nil
        bench.mob(crew, 3, 11, 10, { damage = 100 })
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell ~= "파력무참", true, "the only swell ready is kept for the blast too")
        more.spells["파력무참"] = true
        crew.assigned = nil
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "파력무참", "with a second one ready the first is spent on the fight")
    end },
    { "a mob four tiles straight ahead with the lane clear is pulled in, then leapt at while the pull cools", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 14, 10)
        bench.ready(crew)
        local action = hands.strike(crew, lead, crew.orders.lead)
        bench.equal(action.spell, "초혼비무", "pull first")
        bench.equal(action.face, 2, "faces the mob")
        lead.ready["초혼비무"] = crew.now + 30000
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "쇄혼비무", "leap while the pull cools")
        lead.ready["쇄혼비무"] = crew.now + 30000
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "both cooling")
    end },
    { "no pull through an occupied lane, at another distance, or off the line", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 14, 10)
        bench.mob(crew, 2, 12, 10)
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "mob in the lane")
        crew.mobs[2] = nil
        crew.mobs[1].x = 13
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "three tiles off")
        crew.mobs[1].x, crew.mobs[1].y = 14, 11
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "off the line")
    end },
    { "a striker without a ranged attack draws nothing", function()
        local crew, lead = trio()
        bench.mob(crew, 2, 14, 11)
        bench.ready(crew)
        bench.equal(hands.strike(crew, lead, crew.orders.lead), nil, "action")
    end },
    { "the healer told to raise casts the raise on the fallen before its wards", function()
        local crew, lead, mend = trio()
        lead.dead              = true
        bench.ready(crew)
        local action = hands.tend(crew, mend, crew.orders.mend)
        bench.equal(action.spell, "부활", "spell")
        bench.equal(action.target, "lead", "target")
    end },
    { "a raise waits while a living member is about to die", function()
        local crew, lead, mend, more = trio()
        lead.dead                    = true
        warded(crew, mend)
        warded(crew, more)
        more.hp = 30000
        bench.mob(crew, 1, 12, 14)
        bench.mob(crew, 2, 13, 13)
        bench.ready(crew)
        local action = hands.tend(crew, mend, crew.orders.mend)
        assert(action.spell ~= "부활", "raised while a member was dying")
    end },
    { "a raise is held while a mob beside the body would strike before the heals make it stand a blow", function()
        local crew, lead, mend = trio()
        lead.dead              = true
        bench.mob(crew, 1, 11, 10, { acted = crew.now - 700 })
        bench.ready(crew)
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp), true, "doomed")
        local action = hands.tend(crew, mend, crew.orders.mend)
        assert(action == nil or action.spell ~= "부활", "raised beside a mob")
    end },
    { "a mob beside the body that has skipped a whole action does not hold the raise", function()
        local crew, lead = trio()
        lead.dead        = true
        bench.mob(crew, 1, 11, 10, { acted = crew.now - 3000 })
        bench.ready(crew)
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp), false, "doomed")
    end },
    { "a mob busy with a living member beside it does not hold the raise", function()
        local crew, lead, mend, more = trio()
        lead.dead                    = true
        more.x, more.y               = 12, 10
        bench.mob(crew, 1, 11, 10, { aims = "more" })
        bench.ready(crew)
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp), false, "doomed")
    end },
    { "a mob far enough to arrive after the heals does not hold the raise", function()
        local crew, lead = trio()
        lead.dead        = true
        bench.mob(crew, 1, 10, 5)
        bench.ready(crew)
        bench.equal(hands.doomed(crew, lead, crew.orders.mend.steady.hp), false, "doomed")
        bench.equal(hands.doomed(crew, lead, 0), true, "doomed with no heal to follow")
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
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "공력증강", "spell")
    end },
    { "a healer out of mana charges however little hp it has", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        mend.mp, mend.hp = 100, 300000
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "공력증강", "spell")
    end },
    { "a healer out of mana beside a mob guards itself before it charges", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        bench.ready(crew)
        mend.mp, mend.hp = crew.orders.mend.guard.mp, 300000
        bench.mob(crew, 1, mend.x + 1, mend.y)
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, crew.orders.mend.guard.spell, "guard first")
        mend.buffs[crew.orders.mend.guard.spell] = crew.now + 12000
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "공력증강", "charge under the guard")
    end },
    { "a healer beside a mob without mana for its guard charges anyway", function()
        local crew, lead, mend, more = trio()
        warded(crew, lead)
        warded(crew, mend)
        warded(crew, more)
        bench.ready(crew)
        mend.mp, mend.hp = crew.orders.mend.guard.mp - 1, 300000
        bench.mob(crew, 1, mend.x + 1, mend.y)
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "공력증강", "spell")
    end },
    { "a sweep is cast only when it strikes four fifths of its tiles, and two fifths once it has waited a whole cooldown", function()
        local crew, lead = trio()
        local function cast()
            bench.ready(crew)
            local action = hands.strike(crew, lead, crew.orders.lead)
            return action ~= nil and action.spell or nil, action
        end
        for id, tile in ipairs({ { 13, 8 }, { 13, 9 }, { 13, 10 }, { 13, 11 }, { 13, 12 }, { 12, 9 }, { 12, 11 } }) do
            bench.mob(crew, id, tile[1], tile[2], { damage = 100 })
        end
        bench.equal(cast() ~= "극'백호참" and cast() ~= "어검술", true, "seven of nine: held")
        bench.mob(crew, 8, 12, 10, { damage = 100 })
        local spell, action = cast()
        bench.equal(spell, "극'백호참", "eight of nine: cast")
        bench.equal(action.face, 2, "faces them")
        bench.equal(action.count, 8, "hits")
        crew.mobs[1], crew.mobs[5] = nil, nil
        bench.equal(cast() ~= "극'백호참", true, "six of nine at once: held")
        lead.idle["극'백호참"] = crew.now - 30000
        bench.equal(cast(), "극'백호참", "six of nine after half a cooldown: cast")
        crew.mobs[2], crew.mobs[3] = nil, nil
        bench.equal(cast() ~= "극'백호참", true, "four of nine after half a cooldown: held")
        lead.idle["극'백호참"] = crew.now - 60000
        bench.equal(cast(), "극'백호참", "four of nine after a whole cooldown: cast")
        crew.mobs[4] = nil
        bench.equal(cast() ~= "극'백호참", true, "three of nine: never")
        lead.ready["극'백호참"] = crew.now + 60000
        crew.mobs[8] = nil
        bench.equal(cast() ~= "어검술", true, "two of four at once: held")
        lead.idle["어검술"] = crew.now - 60000
        spell, action = cast()
        bench.equal(spell, "어검술", "two of four after a whole cooldown: cast")
        bench.equal(action.count, 2, "hits")
    end },
    { "the all-in strike is cast only on a mob the half strike leaves alive, with no other blow due before the heals lift the bar", function()
        local crew, lead = trio()
        local prey = bench.mob(crew, 1, 11, 10, { damage = 1000 })
        lead.spells["동귀어진"] = true
        bench.ready(crew)
        prey.hp = lead.hp + 1
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "동귀어진", "ends it")
        prey.hp = lead.hp
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "백호참", "the half strike ends it")
        prey.hp = lead.hp * 2 + 1
        bench.equal(hands.strike(crew, lead, crew.orders.lead).spell, "백호참", "would live through it")
        prey.hp = lead.hp + 1
        bench.mob(crew, 2, 10, 9, { damage = 1000, acted = crew.now - 750 })
        bench.ready(crew)
        local action = hands.strike(crew, lead, crew.orders.lead)
        bench.equal(action.spell ~= "동귀어진", true, "another mob beside me")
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
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell ~= "백호의희원'첨", true, "only the striker is hurt")
        more.hp = more.max_hp // 2
        mend.mp = (lead.max_hp - lead.hp) * 2 // 3
        more.mp = mend.mp
        bench.ready(crew)
        bench.equal(hands.tend(crew, mend, crew.orders.mend).spell, "백호의희원'첨", "two are hurt")
        bench.equal(hands.tend(crew, more, crew.orders.more).spell ~= "백호의희원'첨", true, "one healer casts it")
    end },
}
