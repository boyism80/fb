return {
    cast_rate   = 10.0,
    multipliers = { ["투명"] = 8 },
    back_attack = 2.0,
    buff_tick   = 1,
    splashes    = { ["측면공격"] = { rate = 1.0, sides = 2 }, ["후면공격"] = { rate = 1.0, sides = 1 } },
    echoes      = { "분신" },
    spells      = {
        ["거륵주독"] = { role = "DEBUFF", type = "TARGET", mp = 0, buff_time = 10, dot = 0.024, dot_floor = 1, paralysis = false, blind = false, resists = { "POISON" } },
        ["건곤대나이"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 40,
            front = true,
            hp_cost = 0.6666666666666666,
            damage_hp = 1,
            hp = function(me)
                return me.hp * 2 // 3
            end,
            damage = function(me) return me.hp end
        },
        ["검신검귀"] = { role = "ENCHANT", type = "INPUT", mp = 60, damage = 150 },
        ["경수"] = { role = "DISGUISE", type = "INPUT", mp = 30 },
        ["기문방술"] = { role = "BUFF", type = "NORMAL", mp = 600, self = true, others = true, buff_time = 30, delay = 120 },
        ["공력주입"] = { role = "TRANSFER", type = "TARGET", mp = function(me) return me.mp end },
        ["공력증강"] = { role = "CHARGE", type = "NORMAL", mp = 30, hp_cost = 0.4, hp_floor = 100, chance = 0.5, chance_int = 0.00196078431372549 },
        ["구름의기원"] = { role = "HEAL", type = "TARGET", mp = 120, hp = 500, self = false, group = false },
        ["구름의희원"] = { role = "HEAL", type = "TARGET", mp = 480, hp = 500, self = false, group = false },
        ["귀염추혼소"] = { role = "DEBUFF", effect = 39, type = "NORMAL", mp = 600, buff_time = 425, delay = 30, sight = true, stats = { buff_defense = 50 }, paralysis = false, blind = false },
        ["귀환"] = { role = "TRAVEL", type = "NORMAL", mp = 30 },
        ["극진뢰격참주"] = { role = "ATTACK", type = "TARGET", mp = 360, damage = 3580 },
        ["극진뢰격참주'첨"] = { role = "AREA", type = "NORMAL", mp = 470, damage = 3560 },
        ["극진백열참주"] = { role = "ATTACK", type = "TARGET", mp = 360, damage = 3580 },
        ["극진백열참주'첨"] = { role = "AREA", type = "NORMAL", mp = 470, damage = 3560 },
        ["극진자천무주"] = { role = "ATTACK", type = "TARGET", mp = 360, damage = 3580 },
        ["극진자천무주'첨"] = { role = "AREA", type = "NORMAL", mp = 470, damage = 3560 },
        ["극진화열참주"] = { role = "ATTACK", type = "TARGET", mp = 360, damage = 3580 },
        ["극진화열참주'첨"] = { role = "AREA", type = "NORMAL", mp = 470, damage = 3560 },
        ["극'백호참"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 50,
            front = true,
            cone = { { 1, 0 }, { 2, -1 }, { 2, 0 }, { 2, 1 }, { 3, -2 }, { 3, -1 }, { 3, 0 }, { 3, 1 }, { 3, 2 } },
            delay = 60,
            hp_cost = 0.5,
            damage_hp = 1,
            hp = function(me) return me.hp // 2 end,
            damage = function(me) return me.hp end
        },
        ["금강불체"] = { role = "BUFF", type = "NORMAL", mp = 600, self = true, others = false, buff_time = 12, chance = 0.3, trigger = "EMERGENCY" },
        ["금강퇴"] = { role = "ATTACK", type = "NORMAL", mp = 0, damage = 120, front = true, hp_spend = 120 },
        ["금수"] = { role = "DISGUISE", type = "INPUT", mp = 30 },
        ["노도성황"] = { role = "DEBUFF", effect = 96, type = "TARGET", mp = 30, buff_time = 30, delay = 255, dot = 0.02, paralysis = false, blind = false },
        ["노획"] = { role = "LOOT", type = "NORMAL", mp = 30 },
        ["누리의기원"] = { role = "HEAL", type = "NORMAL", mp = 30, hp = 50, self = true, group = false },
        ["누리의빛"] = { role = "INSPECT", type = "NORMAL", mp = 30 },
        ["누리의힘"] = { role = "BUFF", type = "NORMAL", mp = 30, self = true, others = false, buff_time = 180, boost = { buff_str = 3 }, stats = { buff_str = 3 } },
        ["대력검신"] = { role = "ENCHANT", type = "INPUT", mp = 60, damage = 200 },
        ["대지의기원"] = { role = "HEAL", type = "TARGET", mp = 50, hp = 50, self = false, group = false },
        ["록란조"] = { role = "DEBUFF", type = "TARGET", mp = 0, buff_time = 10, dot = 0.032, dot_floor = 1, paralysis = false, blind = false, resists = { "POISON" } },
        ["마기지체"] = { role = "BUFF", type = "NORMAL", mp = 160, self = true, others = false, buff_time = 60, delay = 180 },
        ["대지의빛"] = { role = "INSPECT", type = "TARGET", mp = 30 },
        ["대지의힘"] = { role = "BUFF", type = "TARGET", mp = 30, self = false, others = true, buff_time = 5, boost = { buff_str = 3 }, stats = { buff_str = 3 } },
        ["동귀어진"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 350,
            hp_cost = 1.0,
            damage_hp = 2,
            hp = function(me)
                return me
                    .hp - 10
            end,
            damage = function(me) return me.hp * 2 end
        },
        ["동해의기원"] = { role = "HEAL", type = "TARGET", mp = 30, hp = 100, self = false, group = false },
        ["뢰격주"] = { role = "ATTACK", type = "TARGET", mp = 180, damage = 530 },
        ["뢰격주'첨"] = { role = "AREA", type = "NORMAL", mp = 250, damage = 510 },
        ["뢰격참주"] = { role = "ATTACK", type = "TARGET", mp = 250, damage = 740 },
        ["뢰격참주'첨"] = { role = "AREA", type = "NORMAL", mp = 330, damage = 720 },
        ["뢰진주"] = { role = "ATTACK", type = "TARGET", mp = 120, damage = 320 },
        ["뢰진주'첨"] = { role = "AREA", type = "NORMAL", mp = 180, damage = 300 },
        ["만파지독"] = { role = "DEBUFF", effect = 1, type = "NORMAL", mp = 600, buff_time = 7, delay = 60, box = { x = 8, y = 7 }, paralysis = true, blind = false, resists = { "PARALYSIS" } },
        ["마비"] = { role = "DEBUFF", effect = 1, type = "TARGET", mp = 80, buff_time = 20, paralysis = true, blind = false, resists = { "PARALYSIS" } },
        ["망각"] = { role = "ESCAPE", type = "TARGET", mp = 60 },
        ["맹수"] = { role = "DISGUISE", type = "INPUT", mp = 30 },
        ["멍석말이"] = { role = "DEBUFF", type = "TARGET", mp = 0, buff_time = 20, dot = 0.027, dot_floor = 100, paralysis = false, blind = false, resists = { "POISON" } },
        ["무력화"] = { role = "DISPEL", type = "TARGET", mp = 500 },
        ["무영보법"] = { role = "BUFF", type = "NORMAL", mp = 30, self = true, others = false, buff_time = 540, boost = { buff_speed = 1 }, stats = { buff_speed = 1 } },
        ["무형검"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 180,
            front = true,
            mark = { defense = 40, time = 2, buff = "무형술" },
            delay = 60,
            hp_cost = 0.5,
            damage_hp = 1,
            hp = function(me) return me.hp // 2 end,
            damage = function(me) return me.hp + math.min(20000, me.mp) end
        },
        ["무장"] = { role = "BUFF", type = "TARGET", mp = 30, self = true, others = true, buff_time = 180, boost = { buff_defense = 10 }, stats = { buff_defense = -10 } },
        ["바다의기원"] = { role = "HEAL", type = "NORMAL", mp = 50, hp = 100, self = true, group = false },
        ["바다의빛"] = { role = "INSPECT", type = "TARGET", mp = 30 },
        ["반탄공"] = { role = "BUFF", type = "NORMAL", mp = 0, self = true, others = false, buff_time = 30, delay = 61 },
        ["백령주"] = { role = "ATTACK", type = "TARGET", mp = 180, damage = 530 },
        ["백령주'첨"] = { role = "AREA", type = "NORMAL", mp = 250, damage = 510 },
        ["백열장"] = { role = "ATTACK", type = "TARGET", mp = 80, damage = 280 },
        ["백열주"] = { role = "ATTACK", type = "TARGET", mp = 120, damage = 320 },
        ["백열주'첨"] = { role = "AREA", type = "NORMAL", mp = 180, damage = 300 },
        ["백열참주"] = { role = "ATTACK", type = "TARGET", mp = 250, damage = 740 },
        ["백열참주'첨"] = { role = "AREA", type = "NORMAL", mp = 330, damage = 720 },
        ["백호검무"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 60,
            front = true,
            replaces = { "필살검무" },
            hp_cost = 0.5,
            damage_hp = 1,
            hp = function(me) return me.hp // 2 end,
            damage = function(me) return me.hp + math.min(me.mp, 20000) end
        },
        ["백호령"] = { role = "BUFF", type = "NORMAL", mp = 30, self = true, others = false, buff_time = 600, boost = { buff_dam = 3 }, stats = { buff_dam = 3 } },
        ["백호참"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 60,
            front = true,
            replaces = { "건곤대나이" },
            hp_cost = 0.5,
            damage_hp = 1,
            hp = function(me) return me.hp // 2 end,
            damage = function(me) return me.hp end
        },
        ["백호의희원"] = {
            role = "HEAL",
            type = "TARGET",
            self = false,
            group = false,
            hp = function(me) return me.mp * 3 // 2 end,
            mp = function(me) return me.mp // 2 end,
            delay = function(me)
                local mp = me.mp or 0
                local delay = mp / 10000
                if mp > 100000 then
                    delay = delay - (mp - 100000) / 100000
                end
                delay = math.max(0, math.floor(delay))
                local pct = ({
                    ["용겸제삼봉"] = 10,
                    ["용겸제사봉"] = 15,
                    ["용겸제오봉"] = 20,
                    ["용겸제육봉"] = 25,
                    ["용겸제칠봉"] = 30,
                    ["용겸제팔봉"] = 35,
                    ["용겸제구봉"] = 40,
                })[me.weapon] or 0
                return delay - delay * pct // 100
            end
        },
        ["백호의희원'첨"] = {
            role = "HEAL",
            type = "NORMAL",
            self = false,
            group = true,
            hp = function(me)
                local count = me.crew or 0
                local left  = me.mp
                local total = 0
                for _ = 1, count do
                    total = total + left * 3 // 2
                    left  = left // 2
                end
                return count > 0 and total // count or 0
            end,
            share = function(me, index)
                local left = me.mp
                for _ = 2, index do
                    left = left // 2
                end
                return left * 3 // 2
            end,
            mp = function(me)
                local left = me.mp
                for _ = 1, math.max(me.crew or 0, 1) do
                    left = left // 2
                end
                return me.mp - left
            end,
            delay = function(me)
                local mp = me.mp or 0
                for _ = 2, math.max(me.crew or 0, 1) do
                    mp = mp // 2
                end
                local delay = mp / 10000
                if mp > 100000 then
                    delay = delay - (mp - 100000) / 100000
                end
                return math.max(0, math.floor(delay))
            end
        },
        ["보호"] = { role = "BUFF", type = "TARGET", mp = 30, self = true, others = true, buff_time = 180, boost = { damage_derate = 1000 }, stats = { damage_derate = 1000 } },
        ["봉황의기원"] = { role = "HEAL", type = "TARGET", mp = 10000, hp = 30000, self = false, group = false },
        ["부활"] = { role = "REVIVE", type = "TARGET", mp = 300 },
        ["분혼경천"] = {
            role = "AREA",
            type = "NORMAL",
            box = { x = 7, y = 6 },
            mp = 200,
            delay = 180,
            damage = function(me) return (me.hp * 3) // 4 end,
            hp_spend = function(me) return me.hp // 2 end,
            physical = true
        },
        ["지옥무영"] = { role = "COPY", type = "NORMAL", mp = 390, delay = 180, buff_time = 40, copies = 3 },
        ["분신"] = { role = "BUFF", type = "NORMAL", mp = 0, self = true, others = false, buff_time = 625 },
        ["비영사천문"] = { role = "TRAVEL", type = "INPUT", mp = 30 },
        ["비영승보"] = { role = "AMBUSH", type = "NORMAL", mp = 0 },
        ["사자후도사"] = { role = "SHOUT", type = "INPUT", mp = 0 },
        ["사자후도적"] = { role = "SHOUT", type = "INPUT", mp = 0 },
        ["사자후술사"] = { role = "SHOUT", type = "INPUT", mp = 0 },
        ["사자후전사"] = { role = "SHOUT", type = "INPUT", mp = 0 },
        ["사중공격"] = { role = "BUFF", type = "NORMAL", mp = 150, self = true, others = false, buff_time = 600, boost = { damage_rate = 3000 }, excludes = { "삼중공격", "오중공격", "이중공격" }, stats = { damage_rate = 3000 } },
        ["삼매진화"] = {
            role = "AREA",
            type = "TARGET",
            damage_mp = 1.5,
            drain = true,
            delay = 60,
            damage = function(me) return math.floor(me.mp * 1.5) end,
            mp = function(me) return me.mp end
        },
        ["삼중공격"] = { role = "BUFF", type = "NORMAL", mp = 60, self = true, others = false, buff_time = 600, boost = { damage_rate = 2000 }, excludes = { "사중공격", "오중공격", "이중공격" }, stats = { damage_rate = 2000 } },
        ["생명의기원"] = { role = "HEAL", type = "TARGET", mp = 300, hp = 5000, self = false, group = false },
        ["선풍각"] = { role = "AREA", type = "TARGET", mp = 120, damage = 256, delay = 6 },
        ["일성선풍각"] = { role = "AREA", type = "TARGET", mp = 360, damage = 424, delay = 5 },
        ["이성선풍각"] = { role = "AREA", type = "TARGET", mp = 580, damage = 592, delay = 4 },
        ["삼성선풍각"] = { role = "AREA", type = "TARGET", mp = 780, damage = 796, delay = 3 },
        ["사성선풍각"] = { role = "AREA", type = "TARGET", mp = 1050, damage = 1064, delay = 2 },
        ["오성선풍각"] = { role = "AREA", type = "TARGET", mp = 1500, damage = 1380, delay = 1 },
        ["성려멸주"] = {
            role = "ATTACK",
            type = "TARGET",
            damage = function(me) return me.max_mp // 10 + (me.int or 0) * 200 end,
            mp = function(me) return me.max_mp // 5 end
        },
        ["성황령"] = { role = "TRAVEL", type = "INPUT", mp = 0 },
        ["소혼강신"] = { role = "SUMMON", type = "INPUT", mp = 30 },
        ["소환"] = { role = "CALL", type = "INPUT", mp = 30 },
        ["쇄혼비무"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 350,
            reach = 4,
            clear = 3,
            dash = 3,
            delay = 30,
            hp_cost = 0.6666666666666666,
            damage_hp = 3,
            hp = function(me) return me.hp * 2 // 3 end,
            damage = function(me) return me.hp * 3 end
        },
        ["시력회복"] = { role = "CURE", cures = { "절망" }, type = "TARGET", mp = 40 },
        ["신검합일"] = { role = "ENCHANT", type = "INPUT", mp = 60, damage = 50 },
        ["신령의기원"] = { role = "HEAL", type = "TARGET", mp = 1000, hp = 10000, self = false, group = false },
        ["신령지익"] = { role = "BUFF", type = "NORMAL", mp = 390, self = true, others = false, buff_time = 45, delay = 120, aura = "신령지익진", radius = 3 },
        ["신령지익진"] = { role = "AURA", type = "NORMAL", mp = 0, boost = { damage_derate = 1000 } },
        ["신의축복"] = { role = "BUFF", type = "NORMAL", mp = 30, self = true, others = false, buff_time = 600, boost = { buff_hit = 3 }, stats = { buff_hit = 3 } },
        ["심안투영"] = { role = "BUFF", type = "NORMAL", mp = 30, self = true, others = false, buff_time = 600 },
        ["야수"] = { role = "DISGUISE", type = "INPUT", mp = 30 },
        ["어검술"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 40,
            front = true,
            cone = { { 1, 0 }, { 2, -1 }, { 2, 0 }, { 2, 1 } },
            delay = 60,
            hp_cost = 0.6666666666666666,
            damage_hp = 1,
            hp = function(me) return me.hp * 2 // 3 end,
            damage = function(me) return me.hp end
        },
        ["오중공격"] = { role = "BUFF", type = "NORMAL", mp = 200, self = true, others = false, buff_time = 600, boost = { damage_rate = 4000 }, excludes = { "사중공격", "삼중공격", "이중공격" }, stats = { damage_rate = 4000 } },
        ["운기"] = { role = "BUFF", type = "NORMAL", mp = 30, self = true, others = false, buff_time = 11, trigger = "MANA", surge = 0.1 },
        ["유인"] = { role = "TAUNT", type = "TARGET", mp = 50, buff_time = 5 },
        ["이기어검"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 180,
            front = true,
            mark = { defense = 30, time = 2, buff = "이기어검술" },
            delay = 30,
            hp_cost = 0.5,
            damage_hp = 1,
            hp = function(me) return me.hp // 2 end,
            damage = function(me) return me.hp + math.min(20000, me.mp) end
        },
        ["이중공격"] = { role = "BUFF", type = "NORMAL", mp = 60, self = true, others = false, buff_time = 600, boost = { damage_rate = 1000 }, excludes = { "사중공격", "삼중공격", "오중공격" }, stats = { damage_rate = 1000 } },
        ["자무주"] = { role = "ATTACK", type = "TARGET", mp = 120, damage = 320 },
        ["자무주'첨"] = { role = "AREA", type = "NORMAL", mp = 180, damage = 300 },
        ["자영무주"] = { role = "ATTACK", type = "TARGET", mp = 180, damage = 530 },
        ["자영무주'첨"] = { role = "AREA", type = "NORMAL", mp = 250, damage = 510 },
        ["자천무주"] = { role = "ATTACK", type = "TARGET", mp = 250, damage = 740 },
        ["자천무주'첨"] = { role = "AREA", type = "NORMAL", mp = 330, damage = 720 },
        ["저주"] = { role = "DEBUFF", effect = 13, type = "TARGET", mp = 30, buff_time = 185, stats = { buff_defense = 30 }, paralysis = false, blind = false, resists = { "CURSE" } },
        ["절망"] = { role = "DEBUFF", effect = 14, type = "TARGET", mp = 80, buff_time = 10, paralysis = false, blind = true, resists = { "DESPAIR", "BLIND" } },
        ["중독"] = { role = "DEBUFF", effect = 14, type = "TARGET", mp = 30, buff_time = 30, dot = 0.05, dot_floor = 100, dot_cap = 14994, paralysis = false, blind = false, resists = { "POISON" } },
        ["지진"] = { role = "AREA", type = "TARGET", mp = 580, damage = 1500 },
        ["지폭지술"] = {
            role = "AREA",
            type = "NORMAL",
            sight = true,
            drain = true,
            delay = 255,
            damage = function(me) return (me.mp * 3) // 2 end,
            mp = function(me) return math.max(me.mp, 30) end
        },
        ["진뢰격참주"] = { role = "ATTACK", type = "TARGET", mp = 330, damage = 1950 },
        ["진뢰격참주'첨"] = { role = "AREA", type = "NORMAL", mp = 400, damage = 1930 },
        ["진백열참주"] = { role = "ATTACK", type = "TARGET", mp = 330, damage = 1950 },
        ["진백열참주'첨"] = { role = "AREA", type = "NORMAL", mp = 400, damage = 1930 },
        ["진백호령"] = { role = "BUFF", type = "NORMAL", mp = 480, self = true, others = false, buff_time = 10, delay = 60, boost = { skill_damage_rate = 500 } },
        ["진자천무주"] = { role = "ATTACK", type = "TARGET", mp = 330, damage = 1950 },
        ["진자천무주'첨"] = { role = "AREA", type = "NORMAL", mp = 400, damage = 1930 },
        ["진화열참주"] = { role = "ATTACK", type = "TARGET", mp = 330, damage = 1950 },
        ["진화열참주'첨"] = { role = "AREA", type = "NORMAL", mp = 400, damage = 1930 },
        ["차폐"] = { role = "BUFF", type = "NORMAL", mp = 100, self = true, others = false, buff_time = 21, trigger = "COVER" },
        ["천공의기원"] = { role = "HEAL", type = "TARGET", mp = 100, hp = 200, self = false, group = false },
        ["천공의희원"] = { role = "HEAL", type = "TARGET", mp = 200, hp = 200, self = false, group = false },
        ["초혼비무"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 350,
            reach = 4,
            clear = 3,
            pull = 1,
            delay = 30,
            hp_cost = 0.6666666666666666,
            damage_hp = 3,
            hp = function(me) return me.hp * 2 // 3 end,
            damage = function(me) return me.hp * 3 end
        },
        ["출두"] = { role = "GOTO", type = "INPUT", mp = 30 },
        ["측면공격"] = { role = "BUFF", type = "NORMAL", mp = 90, self = true, others = false, buff_time = 625 },
        ["탈명사식'지"] = {
            role = "ATTACK",
            type = "TARGET",
            damage_mp = 1.5,
            delay = 120,
            damage = function(me) return math.floor(me.mp * 1.5) end,
            mp = function(me) return me.mp // 2 end
        },
        ["태양의기원"] = { role = "HEAL", type = "TARGET", mp = 240, hp = 1000, self = false, group = false },
        ["태양의희원"] = { role = "HEAL", type = "TARGET", mp = 960, hp = 1000, self = false, group = false },
        ["퇴마주"] = { role = "CURE", cures = { "저주" }, type = "TARGET", mp = 30 },
        ["투명"] = { role = "BUFF", type = "NORMAL", mp = 0, self = true, others = false, buff_time = 180 },
        ["파천검무"] = {
            role = "STRIKE",
            type = "NORMAL",
            mp = 0,
            front = true,
            cone = { { 1, 0 }, { 2, 0 }, { 3, 0 }, { 4, 0 } },
            land = 5,
            delay = 30,
            hp_cost = 0.5,
            damage_hp = 1,
            hp = function(me) return me.hp // 2 end,
            damage = function(me) return me.hp end
        },
        ["파력무참"] = { role = "BUFF", type = "NORMAL", mp = 390, self = true, others = false, buff_time = 45, delay = 120, aura = "파력무참진", radius = 3 },
        ["파력무참진"] = { role = "AURA", type = "NORMAL", mp = 0, boost = { damage_rate = 1000, skill_damage_rate = 1000 } },
        ["파혼술"] = { role = "CURE", cures = { "혼마술" }, type = "TARGET", mp = 30 },
        ["폭류유성"] = {
            role = "AREA",
            type = "NORMAL",
            box = { x = 6, y = 5 },
            delay = 420,
            hp_spend = function(me) return me.hp // 2 end,
            damage = function(me) return math.floor(me.hp * 0.75 + me.mp * 1.5) end,
            mp = function(me) return math.max(30, me.mp // 2) end
        },
        ["포효검황"] = {
            role = "AREA",
            type = "NORMAL",
            sight = true,
            mp = 600,
            delay = 180,
            damage = function(me, mob)
                local steps = 1
                if mob ~= nil then
                    local square = (mob.x - me.x) * (mob.x - me.x) + (mob.y - me.y) * (mob.y - me.y)
                    steps = 0
                    while steps * steps < square do
                        steps = steps + 1
                    end
                end
                return math.max(0, me.hp * (11 - steps) // 10)
            end,
            hp_spend = function(me) return me.hp // 2 end,
            physical = true
        },
        ["필살검무"] = {
            role = "STRIKE",
            type = "NORMAL",
            front = true,
            hp_cost = 0.5,
            damage_hp = 1,
            damage_mp = 1,
            drain = true,
            hp = function(me)
                return me.hp // 2
            end,
            mp = function(me) return math.max(me.mp, 60) end,
            damage = function(me)
                return me
                    .hp + me.mp
            end
        },
        ["하늘의기원"] = { role = "HEAL", type = "NORMAL", mp = 120, hp = 200, self = true, group = false },
        ["해독"] = { role = "CURE", cures = { "중독", "거륵주독", "록란조", "멍석말이" }, type = "TARGET", mp = 30 },
        ["헬파이어"] = {
            role = "ATTACK",
            type = "TARGET",
            damage_mp = 1.5,
            drain = true,
            damage = function(me) return math.floor(me.mp * 1.5) end,
            mp = function(me)
                return me.mp
            end,
            delay = function(me)
                return (7) - (({ ["용랑제삼봉"] = 1, ["용랑제사봉"] = 1, ["용랑제오봉"] = 2, ["용랑제육봉"] = 2, ["용랑제칠봉"] = 3, ["용랑제팔봉"] = 3, ["용랑제구봉"] = 4 })[me.weapon] or 0)
            end
        },
        ["혼돈"] = { role = "DEBUFF", effect = 34, type = "TARGET", mp = 100, buff_time = 2, chance = 0.4, confuse = true, paralysis = false, blind = false },
        ["혼마술"] = { role = "DEBUFF", effect = 39, type = "TARGET", mp = 40, buff_time = 425, stats = { buff_defense = 50 }, paralysis = false, blind = false },
        ["혈겁만파"] = {
            role = "AREA",
            type = "NORMAL",
            box = { x = 6, y = 5 },
            mp = 600,
            delay = 300,
            damage = function(me) return (me.hp * 3) // 4 end,
            hp_spend = function(me) return me.hp // 2 end,
            physical = true
        },
        ["화열참주"] = { role = "ATTACK", type = "TARGET", mp = 250, damage = 740 },
        ["화열참주'첨"] = { role = "AREA", type = "NORMAL", mp = 330, damage = 720 },
        ["화염주"] = { role = "ATTACK", type = "TARGET", mp = 120, damage = 320 },
        ["화염주'첨"] = { role = "AREA", type = "NORMAL", mp = 180, damage = 300 },
        ["화영열주"] = { role = "ATTACK", type = "TARGET", mp = 180, damage = 530 },
        ["화영열주'첨"] = { role = "AREA", type = "NORMAL", mp = 250, damage = 510 },
        ["환군마술"] = { role = "BUFF", type = "NORMAL", mp = 300, self = true, others = true, buff_time = 600 },
        ["환기"] = { role = "BUFF", type = "NORMAL", mp = 300, self = true, others = false, buff_time = 20, delay = 100 },
        ["환마술"] = { role = "BUFF", type = "NORMAL", mp = 300, self = true, others = false, buff_time = 300 },
        ["활력"] = { role = "CURE", cures = { "마비" }, type = "TARGET", mp = 30 },
        ["현자의기원"] = { role = "HEAL", type = "TARGET", mp = 1000, hp = 5000, self = false, group = false },
        ["호체주술"] = { role = "BUFF", type = "NORMAL", mp = 160, self = true, others = false, buff_time = 60, delay = 195 },
        ["후면공격"] = { role = "BUFF", type = "NORMAL", mp = 90, self = true, others = false, buff_time = 625 },
        ["흡성대법"] = { role = "ATTACK", type = "TARGET", mp = 60, damage = 3000, limit = 3000 },
    },
}
