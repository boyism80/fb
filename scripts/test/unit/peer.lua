local bench = require("test.bench")
local peer  = require("crew.peer")

local function made(class, promotion, level, hp, mp)
    return { class = class, promotion = promotion, level = level, max_hp = hp, max_mp = mp }
end

return {
    { "members are peers within the level gap and in the same or the next price band of what both buy, whatever their promotion", function()
        local blade = made("WARRIOR", 4, 99, 1400000, 1516)
        bench.equal(peer.same(blade, made("POET", 4, 99, 750000, 1000000)), true, "hp one band apart, the warrior buys no mp")
        bench.equal(peer.same(blade, made("WARRIOR", 4, 99, 1600000, 1516)), true, "the next hp band")
        bench.equal(peer.same(blade, made("WARRIOR", 4, 99, 2100000, 1516)), false, "three hp bands apart")
        bench.equal(peer.same(blade, made("WARRIOR", 3, 99, 1400000, 1516)), true, "another promotion")
        bench.equal(peer.same(made("POET", 4, 99, 750000, 1000000), made("POET", 4, 99, 750000, 1500000)), false, "healers three mp bands apart")
        bench.equal(peer.same(made("WARRIOR", 0, 63, 4569, 994), made("POET", 0, 63, 3119, 2154)), true, "below the last level, levels alike")
        bench.equal(peer.same(made("WARRIOR", 0, 63, 4569, 994), made("POET", 0, 68, 3500, 2500)), true, "five levels apart")
        bench.equal(peer.same(made("WARRIOR", 0, 63, 4569, 994), made("POET", 0, 69, 3500, 2500)), false, "six levels apart")
        bench.equal(peer.same(made("WARRIOR", 0, 63, 4569, 994), made("POET", 0, 99, 30000, 30000)), false, "far apart in level")
        bench.equal(peer.same(made("WARRIOR", 4, 98, 30000, 1516), made("POET", 4, 99, 30000, 30000)), true, "one level below the last, neither has bought much")
        bench.equal(peer.same(made("WARRIOR", 4, 98, 30000, 1516), made("WARRIOR", 4, 99, 900000, 1516)), true, "the next hp band")
        bench.equal(peer.same(made("WARRIOR", 4, 98, 30000, 1516), made("WARRIOR", 4, 99, 1300000, 1516)), false, "three hp bands above")
    end },
    { "the mates that are no peer of mine are named", function()
        local mine                             = { self = made("POET", 4, 99, 750000, 1000000) }
        local mates                            = { { self = made("WARRIOR", 0, 63, 4569, 994) }, { self = made("WARRIOR", 4, 99, 1400000, 1516) } }
        mates[1].self.name, mates[2].self.name = "low", "high"
        bench.equal(table.concat(peer.strangers(mine, mates), ","), "low", "only the one below")
    end },
    { "a ghost with no plan yet waits for its leader's only while the leader stands alive on its floor", function()
        local lead  = { self = { name = "lead", ghost = false }, world = { map = 1576 } }
        local mates = { { self = { name = "more" }, world = { map = 1576 } }, lead }
        bench.equal(peer.leads(mates, "lead", 1576), true, "alive on my floor")
        bench.equal(peer.leads(mates, "lead", 1575), false, "on another floor")
        lead.self.ghost = true
        bench.equal(peer.leads(mates, "lead", 1576), false, "dead itself")
        lead.self.ghost, lead.world = false, nil
        bench.equal(peer.leads(mates, "lead", 1576), false, "nowhere known")
        bench.equal(peer.leads(mates, "gone", 1576), false, "not known at all")
    end },
}
