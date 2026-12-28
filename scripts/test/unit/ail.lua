local bench   = require("test.bench")
local ail     = require("crew.ail")
local hands   = require("crew.hands")
local hunting = require("crew.data.hunting")
local magic   = require("crew.data.spells")
local post    = require("crew.post")
local state   = require("crew.state")
local tactics = require("crew.tactics")

local KIND = 9999999

local function kind(change, act)
    local mob = { speed = 750, damage = 67000 }
    for key, value in pairs(change) do
        mob[key] = value
    end
    hunting.mobs[KIND] = mob
    local ok, why      = pcall(act)
    hunting.mobs[KIND] = nil
    if ok == false then
        error(why, 0)
    end
end

local function trio(change)
    local crew = bench.crew()
    local lead = bench.join(crew, "lead", "warrior4", 10, 10)
    local mend = bench.join(crew, "mend", "poet4", 10, 13)
    local more = bench.join(crew, "more", "poet4", 12, 13)
    for _, member in pairs(crew.members) do
        for _, cure in ipairs(change or { "활력", "해독", "퇴마주", "파혼술", "시력회복" }) do
            if member ~= lead then
                member.spells[cure] = true
            end
        end
    end
    bench.ready(crew)
    for _, order in pairs(crew.orders) do
        for _, boon in ipairs(order.boons or {}) do
            for _, member in pairs(crew.members) do
                member.buffs[boon.spell] = crew.now + 1000000
            end
        end
    end
    return crew, lead, mend, more
end

local function duty(crew, me)
    return (hands.duty(crew, me, crew.orders[me.name])) or {}
end

return {
    { "a healer's next cast lifts the curse of the member the mobs hit", function()
        local crew, lead, mend, more = trio()
        bench.mob(crew, 1, 10, 9, { damage = 5000 })
        lead.buffs["혼마술"] = crew.now + 60000
        bench.ready(crew)
        local act = duty(crew, mend)
        bench.equal(act.spell, "파혼술", "the cure")
        bench.equal(act.target, "lead", "on the cursed one")
        bench.equal(duty(crew, more).spell == "파혼술", false, "the other healer leaves it to the first")
        bench.equal(ail.cure(crew, mend, crew.orders.mend), nil, "not cast again while the first is on its way")
        crew.now = crew.now + 3 * crew.beat
        bench.equal(ail.cure(crew, mend, crew.orders.mend).spell, "파혼술", "tried again when the curse is still there")
        mend.dead = true
        crew.now  = crew.now + 3 * crew.beat
        bench.ready(crew)
        bench.equal(ail.turn(crew, more).ill, "혼마술", "the other takes over from a fallen one")
    end },
    { "a healer that never casts its cure passes it on after a while", function()
        local crew, lead, mend, more = trio()
        bench.mob(crew, 1, 10, 9, { damage = 5000 })
        lead.buffs["혼마술"] = crew.now + 60000
        bench.ready(crew)
        bench.equal(ail.turn(crew, more), nil, "the first one's turn")
        crew.now = crew.now + crew.pace * crew.horizon
        bench.equal(ail.turn(crew, more).ill, "혼마술", "then the other's")
        bench.equal(ail.turn(crew, mend), nil, "and no longer the first one's")
    end },
    { "two cursed members are cured by two healers at once", function()
        local crew, lead, mend, more = trio()
        bench.mob(crew, 1, 10, 9, { damage = 5000 })
        bench.mob(crew, 2, 12, 14, { damage = 5000 })
        lead.buffs["혼마술"], more.buffs["혼마술"] = crew.now + 60000, crew.now + 60000
        bench.ready(crew)
        local one, two = ail.turn(crew, mend), ail.turn(crew, more)
        bench.equal(one ~= nil and two ~= nil and one.name ~= two.name, true, "one each")
    end },
    { "the heal comes before the cure only when the member lives longer with it", function()
        local crew, lead, mend = trio()
        local job              = { name = "lead", ill = "혼마술" }
        bench.mob(crew, 1, 10, 9, { damage = 20000, acted = crew.now - 700 })
        lead.buffs["혼마술"] = crew.now + 60000
        lead.hp = lead.max_hp
        bench.ready(crew)
        bench.equal(ail.outlasts(crew, mend, crew.orders.mend, job), true, "nobody is dying")
        lead.hp = crew.orders.lead.blow
        bench.ready(crew)
        local bare = tactics.bear(crew, lead, crew.brunt, -50)
        bench.equal(bare < lead.hp, true, "without the curse it stands the blow")
        lead.hp = bare
        bench.ready(crew)
        bench.equal(tactics.dying(crew, lead), true, "the next blow kills")
        bench.equal(ail.outlasts(crew, mend, crew.orders.mend, job), false, "only the heal saves it now")
        bench.equal(lead.buffs["혼마술"], crew.now + 60000, "the judgement leaves the curse where it was")
    end },
    { "the paralysis of a member is weighed against the members on this floor only", function()
        local crew, lead, mend = trio()
        crew.map               = 1578
        crew.powers            = { lead = { total = 600 }, mend = { total = 600 }, more = { total = 0 } }
        crew.bents.lead.melee  = 1
        crew.bents.mend.melee  = 1
        crew.mobs              = {}
        bench.equal(ail.worth(crew, lead, "마비", 6000), 3000, "half the crew is held")
        mend.elsewhere = crew.map + 1
        bench.equal(ail.worth(crew, lead, "마비", 6000), 6000, "all that fight here are held")
        lead.elsewhere       = crew.map + 1
        lead.buffs["마비"] = crew.now + 6000
        bench.equal(ail.worth(crew, lead, "마비", 6000), 0, "nobody here is held up by one away")
        bench.equal(#ail.jobs(crew), 0, "and it asks for no cure")
    end },
    { "a held healer frees itself and its hands do not sleep through the paralysis", function()
        local crew = bench.crew()
        local mend = bench.join(crew, "mend", "poet4", 10, 10)
        mend.spells["활력"] = true
        bench.mob(crew, 1, 10, 9, { damage = 5000 })
        mend.buffs["마비"] = crew.now + 5000
        bench.ready(crew)
        bench.equal(mend.held, crew.now + 5000, "it is held")
        local act = ail.cure(crew, mend, crew.orders.mend)
        bench.equal(act.spell, "활력", "the cure")
        bench.equal(act.target, "mend", "on itself")
    end },
    { "one cast lifts every poison on a member, so a single healer is told to cure it", function()
        local crew, lead, mend, more = trio()
        local kinds                  = magic.spells["해독"].cures
        bench.mob(crew, 1, 10, 9, { damage = 5000 })
        bench.equal(#kinds > 1, true, "more than one poison")
        local sum = 0
        for _, ill in ipairs(kinds) do
            lead.buffs[ill] = crew.now + 10000
            bench.ready(crew)
            local jobs = ail.jobs(crew)
            bench.equal(#jobs, 1, "one job with " .. ill)
            bench.equal(jobs[1].worth > sum, true, "worth more with " .. ill)
            sum = jobs[1].worth
        end
        bench.equal(ail.turn(crew, more), nil, "the other healer is free")
        local act = ail.cure(crew, mend, crew.orders.mend)
        bench.equal(act.spell, "해독", "the cure")
        bench.equal(act.target, "lead", "on the poisoned one")
        bench.equal(#ail.jobs(crew), 0, "all of them on their way out")
        local other, sick, _, second = trio()
        for _, ill in ipairs(kinds) do
            sick.buffs[ill] = other.now + 10000
        end
        bench.ready(other)
        ail.ease(other, mend.eased.name, mend.eased.ill, mend.eased.ends)
        bench.equal(ail.cure(other, second, other.orders.more), nil, "a mate that heard of one cure leaves them all")
    end },
    { "every poison the cure lifts is known, cured alone and counted in the hp to come", function()
        for _, ill in ipairs(magic.spells["해독"].cures) do
            local crew, lead, mend = trio()
            bench.mob(crew, 1, 10, 9, { damage = 5000 })
            bench.ready(crew)
            local reserve  = crew.orders.lead.reserve
            lead.buffs[ill] = crew.now + 10000
            bench.ready(crew)
            bench.equal(crew.orders.lead.reserve > reserve, true, "more hp kept under " .. ill)
            bench.equal(ail.cure(crew, mend, crew.orders.mend).spell, "해독", "cured of " .. ill)
        end
    end },
    { "a curse and a poison are two cures", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 10, 9, { damage = 5000 })
        lead.buffs["혼마술"], lead.buffs["중독"] = crew.now + 60000, crew.now + 10000
        bench.ready(crew)
        bench.equal(#ail.jobs(crew), 2, "one each")
    end },
    { "a poisoned member counts the poison to come", function()
        local crew, lead = trio()
        bench.mob(crew, 1, 10, 9, { damage = 5000 })
        bench.ready(crew)
        local reserve = crew.orders.lead.reserve
        lead.buffs["중독"] = crew.now + 15000
        bench.ready(crew)
        local dose = tactics.ache(crew, lead, magic.spells["중독"])
        bench.equal(crew.orders.lead.reserve, reserve + 4 * dose, "four ticks in the window")
        local flows = tactics.venom(crew, lead, 100)
        bench.equal(flows, nil, "the poison itself never kills")
        lead.hp = 3 * dose + 2 * crew.orders.lead.blow
        local poisoned = tactics.lasts(crew, lead, crew.orders.lead, lead.hp, lead.facing)
        lead.buffs["중독"] = nil
        bench.equal(poisoned < tactics.lasts(crew, lead, crew.orders.lead, lead.hp, lead.facing), true, "it lasts shorter")
    end },
    { "a curse nobody can lift raises the blow a member counts on, and a mob that lays one raises the hp it keeps", function()
        kind({ hexes = { { spell = "저주", chance = 0.3, delay = 30000, shape = "target" } } }, function()
            local crew = bench.crew()
            local one  = bench.join(crew, "one", "warrior4", 10, 10)
            bench.join(crew, "two", "warrior4", 12, 10)
            local mob = bench.mob(crew, 1, 10, 9, { damage = 5000, aims = "one", dealt = { one = 100 } })
            bench.ready(crew)
            local blow, reserve = crew.orders.one.blow, crew.orders.one.reserve
            mob.id              = KIND
            bench.ready(crew)
            bench.equal(crew.orders.one.blow, blow, "not cursed yet")
            bench.equal(crew.orders.one.reserve > reserve, true, "keeps more hp near the curser")
            one.buffs["저주"] = crew.now + 60000
            bench.ready(crew)
            bench.equal(crew.orders.one.blow > blow, true, "the cursed blow")
            bench.equal(ail.cure(crew, one, crew.orders.one), nil, "nobody knows a cure")
            crew.now = crew.now + 60000
            bench.ready(crew)
            bench.equal(crew.orders.one.blow, blow, "back when it ends")
        end)
    end },
    { "a curse laid again at once is not cured over and over", function()
        kind({ hexes = { { spell = "혼마술", chance = 1, delay = 0, shape = "target" } } }, function()
            local crew, lead, mend = trio()
            for index, spot in ipairs({ { 10, 9 }, { 9, 10 }, { 11, 10 }, { 10, 8 }, { 9, 9 }, { 11, 9 } }) do
                bench.mob(crew, index, spot[1], spot[2], { id = KIND, damage = 5000, aims = "lead", dealt = { lead = 100 } })
            end
            lead.buffs["혼마술"] = crew.now + 60000
            bench.ready(crew)
            bench.equal(ail.recast(crew, lead, "혼마술") < 200, true, "laid again within a fifth of a second")
            bench.equal(ail.turn(crew, mend), nil, "left alone")
            for _, mob in pairs(crew.mobs) do
                mob.id = nil
            end
            bench.equal(ail.turn(crew, mend).ill, "혼마술", "worth it when it stays off")
        end)
    end },
    { "with no mob in sight every ailment is cured", function()
        local crew, lead, mend = trio()
        lead.buffs["저주"] = crew.now + 20000
        bench.ready(crew)
        bench.equal(ail.cure(crew, mend, crew.orders.mend).spell, "퇴마주", "nothing better to do")
    end },
    { "a blinded member is cured, after the ailment that costs it hp", function()
        local crew, lead, mend = trio()
        lead.buffs["절망"] = crew.now + 10000
        bench.ready(crew)
        local act = duty(crew, mend)
        bench.equal(act.spell, "시력회복", "the cure")
        bench.equal(act.target, "lead", "on the blinded one")
        crew, lead, mend = trio()
        bench.mob(crew, 1, 10, 9, { damage = 5000 })
        lead.buffs["절망"], lead.buffs["혼마술"] = crew.now + 10000, crew.now + 60000
        bench.ready(crew)
        bench.equal(ail.jobs(crew)[1].ill, "혼마술", "the curse first")
        bench.equal(#ail.jobs(crew), 2, "both to cure")
        crew, lead, mend = trio()
        mend.buffs["절망"] = crew.now + 10000
        bench.ready(crew)
        bench.equal(ail.cure(crew, mend, crew.orders.mend).target, "mend", "a healer cures itself")
    end },
    { "a mage cures itself before a paralysis that can wait a cast, after one that cannot", function()
        for _, case in ipairs({ { gone = 0, spell = "해독" }, { gone = 250, spell = "마비" } }) do
            local crew = bench.crew()
            local mage = bench.join(crew, "mage", "mage4", 10, 10)
            mage.spells["만파지독"] = nil
            bench.mob(crew, 1, 10, 9, { damage = 50000, period = 750, acted = crew.now - case.gone, aims = "mage", hp = 90000000, max_hp = 90000000 })
            mage.buffs["중독"] = crew.now + 15000
            bench.ready(crew)
            mage.fend = tactics.fend(crew, mage, crew.orders.mage)
            bench.equal(mage.fend.act.kind, "stun", "the paralysis is planned")
            bench.equal(mage.fend.slack >= crew.beat, case.spell == "해독", "a cast to spare")
            bench.equal(duty(crew, mage).spell, case.spell, "blow in " .. 750 - case.gone)
        end
    end },
    { "a mob that shed its curse is cursed again, one that did not is left", function()
        kind({ sheds = { { cures = { "혼마술", "저주" }, effect = 49, chance = 0.03, delay = 0 } } }, function()
            local mob = { id = KIND }
            bench.equal(tactics.sheds(mob, "혼마술", 1000, { [49] = 2000 }), 2000, "shown after the curse")
            bench.equal(tactics.sheds(mob, "혼마술", 3000, { [49] = 2000 }), nil, "an older one")
            bench.equal(tactics.sheds(mob, "마비", 1000, { [49] = 2000 }), nil, "not lifted by it")
            bench.equal(tactics.sheds({ id = 1 }, "혼마술", 1000, { [49] = 2000 }), nil, "a kind that sheds nothing")
            bench.equal(math.floor(tactics.keeps(nil, mob, "혼마술") + 0.5), 25000, "kept some 25 s")
        end)
    end },
    { "a cure a mate has just cast is not cast again by another healer that sees the ailment still", function()
        local crew, lead, mend, more = trio()
        lead.buffs["저주"] = crew.now + 60000
        bench.equal(ail.cure(crew, mend, crew.orders.mend).target, "lead", "the first healer cures")
        local other, sick, _, second = trio()
        sick.buffs["저주"] = other.now + 60000
        ail.ease(other, mend.eased.name, mend.eased.ill, mend.eased.ends)
        bench.equal(ail.cure(other, second, other.orders.more), nil, "the second one heard of it")
        other.now = mend.eased.ends
        bench.equal(ail.turn(other, other.members.mend) ~= nil or ail.turn(other, second) ~= nil, true, "cured again when it stays")
    end },
    { "while a blast is about to be fired only its owner and the healer that lays the aura for it hold their cures", function()
        local crew, lead, mend, more = trio()
        lead.buffs["저주"] = crew.now + 60000
        crew.firing, crew.firer, crew.blaster = true, "mend", "lead"
        bench.equal(ail.cure(crew, mend, crew.orders.mend), nil, "the one that lays the aura")
        crew.firer = "more"
        bench.equal(ail.cure(crew, mend, crew.orders.mend).target, "lead", "the other one cures")
    end },
    { "the healer that lays the aura for a blast cures while the aura is a cast away or already laid", function()
        for _, case in ipairs({ { aided = 0 }, { aided = 1, cures = true }, { aided = 0, laid = true, cures = true } }) do
            local crew, lead, mend = trio()
            lead.buffs["저주"] = crew.now + 60000
            crew.firing, crew.firer, crew.blaster, crew.aided = true, "mend", "lead", case.aided * crew.beat
            crew.orders.mend.aura = { spell = "파력무참", mp = 0, reach = { x = 3, y = 3 } }
            mend.buffs["파력무참"] = case.laid and crew.now + 5000 or nil
            bench.equal(ail.cure(crew, mend, crew.orders.mend) ~= nil, case.cures == true, "aided " .. case.aided .. " laid " .. tostring(case.laid))
        end
    end },
    { "an ailment laid, lifted or cured is news to the mates, other buffs are not", function()
        local crew, lead, mend = trio()
        local quiet = ail.news(lead)
        lead.buffs["무장"] = crew.now + 60000
        bench.equal(ail.news(lead), quiet, "a ward")
        lead.buffs["저주"] = crew.now + 60000
        local laid = ail.news(lead)
        bench.equal(laid ~= quiet, true, "laid")
        lead.buffs["저주"] = nil
        bench.equal(ail.news(lead), quiet, "lifted")
        lead.buffs["저주"] = crew.now + 60000
        local before = ail.news(mend)
        ail.cure(crew, mend, crew.orders.mend)
        bench.equal(ail.news(mend) ~= before, true, "a cure cast")
    end },
    { "a curse is worth what it lasts until the mob's turn comes", function()
        kind({ sheds = { { cures = { "혼마술", "저주" }, effect = 49, chance = 0.03, delay = 0 } } }, function()
            local crew, lead = trio()
            local near       = bench.mob(crew, 1, 10, 9, { hp = 2000000 })
            local far        = bench.mob(crew, 2, 10, 5, { hp = 2000000 })
            bench.ready(crew)
            bench.equal(tactics.outlives(crew, lead, far, "혼마술"), far.hp, "a kind that sheds nothing keeps it to the end")
            near.id, far.id = KIND, KIND
            local first, last = tactics.outlives(crew, lead, near, "혼마술"), tactics.outlives(crew, lead, far, "혼마술")
            bench.equal(first < near.hp, true, "shed before the mob is felled")
            bench.equal(last < first, true, "less for the mob whose turn is later")
        end)
    end },
    { "a debuff laid on a bot that knows the same spell is posted, a cooldown is not", function()
        local seen = { spells = { { name = "저주" }, { name = "만파지독" } }, buffs = { "저주", "만파지독" } }
        bench.equal(table.concat(post.worn(seen), ","), "저주", "the curse only")
    end }
}
