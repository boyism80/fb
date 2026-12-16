return {
    guide   = { "낙랑" },
    floor   = "왕초보사냥1",
    arts    = {
        {
            spell  = "백열장",
            item   = "고구려비단",
            price  = 2000,
            seller = { "비단장수" },
            start  = { npcs = { "고구려무도가" }, answers = { 1 } },
            trial  = { npcs = { "소림사승려" }, answers = { 1, 2, 1 } },
        },
    },
    scrolls = {
        { item = "낙랑의두루마리1", gives = { ["노란비서"] = 1 } },
        { item = "낙랑의두루마리2", eat = { name = "도톨", count = 2 } },
        { item = "낙랑의두루마리3", wield = "초심자의목도" },
        { item = "낙랑의두루마리4", floor = true, gives = { ["노란비서"] = 10 } },
        { item = "낙랑의두루마리5", kills = { [1] = 5, [2] = 5 } },
        { item = "낙랑의두루마리6", level = 3, answers = { 3, 3, 3, 1 } },
        { item = "낙랑의두루마리7", level = 5 },
        { item = "낙랑의두루마리8", calling = true },
    },
}
