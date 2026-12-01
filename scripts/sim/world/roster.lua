return {
    solo_count = 40,
    solo = {
        data = "sim.data.snapshots_1",
        classes = { WARRIOR = true, ROGUE = true },
        band = 10,
        per = 2,
        duration = 600000,
        rezen_multiplier = 1.0,
        exp_multiplier = 1.0,
        exp_limit = true,
        latency = 100,
        step = 250,
        transfer = 4500,
        output = "logs/brain-sim",
        prepared = true,
    },
    team = {
        data = "sim.data.snapshots_1",
        duration = 1800000,
        rezen_multiplier = 1.0,
        exp_multiplier = 1.0,
        exp_limit = true,
        latency = 100,
        step = 250,
        transfer = 4500,
        acts = true,
        together = true,
        output = "logs/brain-sim/team",
        teams = {
            {
                name = "WA+PO",
                prepared = true,
                ground = { map = 957, bundle = "남경" },
                members = {
                    { class = "WARRIOR", low = 63, high = 79, spells = { "건곤대나이" } },
                    { class = "POET", low = 60, high = 79, spells = { "혼마술", "공력증강" } },
                }
            },
            {
                name = "RO+PO",
                prepared = true,
                ground = { map = 957, bundle = "남경" },
                members = {
                    { class = "ROGUE", low = 50, high = 69, spells = { "필살검무", "투명", "비영승보" } },
                    { class = "POET", low = 60, high = 79, spells = { "혼마술", "공력증강" } },
                }
            },
            {
                name = "WA9+PO",
                prepared = true,
                ground = {},
                members = {
                    { class = "WARRIOR", low = 63, high = 79, without = { "건곤대나이" } },
                    { class = "POET", low = 60, high = 79, spells = { "혼마술", "공력증강" } },
                }
            },
            {
                name = "MA",
                prepared = true,
                members = {
                    { class = "MAGE", low = 60, high = 79, spells = { "공력증강", "마비", "절망", "중독" } },
                }
            },
            {
                name = "PO",
                prepared = true,
                members = {
                    { class = "POET", low = 40, high = 79, spells = { "공력증강" } },
                }
            },
            {
                name = "WA",
                prepared = true,
                members = {
                    { class = "WARRIOR", low = 63, high = 79, spells = { "건곤대나이" } },
                }
            },
            {
                name = "RO",
                prepared = true,
                members = {
                    { class = "ROGUE", low = 50, high = 69, spells = { "필살검무" } },
                }
            },
            {
                name = "profile 63+65",
                prepared = true,
                ground = {},
                members = {
                    { class = "WARRIOR", profile = "warrior63" },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "profile 50+65 form",
                prepared = true,
                drops = true,
                ground = { map = 22 },
                members = {
                    { class = "ROGUE", profile = "rogue50" },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "profile mage60",
                prepared = true,
                drops = true,
                ground = { map = 22 },
                members = {
                    { class = "MAGE", profile = "mage60" },
                },
            },
            {
                name = "profile 63+65 west",
                prepared = true,
                ground = { bundle = "서쪽해안가" },
                members = {
                    { class = "WARRIOR", profile = "warrior63" },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "profile trio",
                prepared = true,
                drops = true,
                ground = {},
                members = {
                    { class = "WARRIOR", profile = "warrior63" },
                    { class = "ROGUE", profile = "rogue50" },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "profile trio rooted",
                prepared = true,
                drops = true,
                ground = {},
                members = {
                    { class = "WARRIOR", profile = "warrior63" },
                    { class = "ROGUE", profile = "rogue50", rooted = { from = 200000, to = 320000 } },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "profile wrpp",
                prepared = true,
                drops = true,
                ground = {},
                stock = {
                    { name = "동동주", count = 200, copies = 5 },
                    { name = "노란비서", count = 200 },
                    { name = "홍주", count = 100, copies = 3 },
                    { name = "마법의시약", count = 100 },
                    { name = "팔과탕", count = 50 },
                },
                members = {
                    { class = "WARRIOR", profile = "warrior3" },
                    { class = "ROGUE", profile = "rogue3" },
                    { class = "POET", profile = "poet4" },
                    { class = "POET", profile = "poet4b" },
                },
            },
            {
                name = "profile wppp",
                prepared = true,
                drops = true,
                ground = {},
                stock = {
                    { name = "동동주", count = 200, copies = 5 },
                    { name = "노란비서", count = 200 },
                    { name = "홍주", count = 100, copies = 3 },
                    { name = "마법의시약", count = 100 },
                    { name = "팔과탕", count = 50 },
                },
                members = {
                    { class = "WARRIOR", profile = "warrior3" },
                    { class = "POET", profile = "poet3" },
                    { class = "POET", profile = "poet3b" },
                    { class = "POET", profile = "poet3" },
                },
            },
            {
                name = "profile w4pp",
                prepared = true,
                drops = true,
                ground = {},
                stock = {
                    { name = "동동주", count = 200, copies = 5 },
                    { name = "노란비서", count = 200 },
                    { name = "홍주", count = 100, copies = 3 },
                    { name = "마법의시약", count = 100 },
                    { name = "팔과탕", count = 50 },
                },
                members = {
                    { class = "WARRIOR", profile = "warrior4" },
                    { class = "POET", profile = "poet4" },
                    { class = "POET", profile = "poet4b" },
                },
            },
            {
                name = "profile wrpp dry",
                prepared = true,
                drops = true,
                ground = {},
                stock = {
                    { name = "동동주", count = 200, copies = 5 },
                    { name = "노란비서", count = 200 },
                    { name = "홍주", count = 100, copies = 3 },
                    { name = "마법의시약", count = 100 },
                },
                members = {
                    { class = "WARRIOR", profile = "warrior3" },
                    { class = "ROGUE", profile = "rogue3" },
                    { class = "POET", profile = "poet4" },
                    { class = "POET", profile = "poet4b" },
                },
            },
            {
                name = "profile rp 유령굴",
                prepared = true,
                drops = true,
                ground = { bundle = "동부여유령굴" },
                stock = {
                    { name = "동동주", count = 200, copies = 5 },
                    { name = "노란비서", count = 200 },
                    { name = "홍주", count = 100, copies = 3 },
                    { name = "마법의시약", count = 100 },
                    { name = "팔과탕", count = 50 },
                },
                members = {
                    { class = "ROGUE", profile = "rogue99" },
                    { class = "POET", profile = "poet99" },
                },
            },
            {
                name = "profile rp 해골굴",
                prepared = true,
                drops = true,
                ground = { bundle = "국내해골굴" },
                stock = {
                    { name = "동동주", count = 200, copies = 5 },
                    { name = "노란비서", count = 200 },
                    { name = "홍주", count = 100, copies = 3 },
                    { name = "마법의시약", count = 100 },
                    { name = "팔과탕", count = 50 },
                },
                members = {
                    { class = "ROGUE", profile = "rogue99" },
                    { class = "POET", profile = "poet99" },
                },
            },
            {
                name = "profile pair rooted healer",
                prepared = true,
                drops = true,
                ground = {},
                members = {
                    { class = "WARRIOR", profile = "warrior63" },
                    { class = "POET", profile = "poet65", rooted = { from = 200000, to = 320000 } },
                },
            },
            {
                name = "profile pair rooted striker",
                prepared = true,
                drops = true,
                ground = {},
                members = {
                    { class = "WARRIOR", profile = "warrior63", rooted = { from = 200000, to = 320000 } },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "profile swap",
                prepared = true,
                drops = true,
                ground = { map = 22 },
                members = {
                    { class = "WARRIOR", profile = "warrior63swap" },
                    { class = "POET", profile = "poet65swap" },
                },
            },
            {
                name = "stage group",
                prepared = true,
                drops = true,
                prepared = true,
                ground = { form = true, map = 22 },
                members = {
                    { class = "WARRIOR", profile = "warrior63" },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "stage supply",
                ground = {},
                members = {
                    { class = "WARRIOR", profile = "warrior63" },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "stage wp99",
                ground = {},
                members = {
                    { class = "WARRIOR", profile = "warrior99" },
                    { class = "POET", profile = "poet99" },
                },
            },
            {
                name = "profile 63+65 form",
                prepared = true,
                drops = true,
                ground = { map = 22 },
                members = {
                    { class = "WARRIOR", profile = "warrior63" },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "profile 63+65 no strike",
                prepared = true,
                ground = {},
                members = {
                    { class = "WARRIOR", profile = "warrior63", drop = { "건곤대나이" } },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "WA63+PO65",
                prepared = true,
                ground = {},
                members = {
                    { class = "WARRIOR", low = 62, high = 66 },
                    { class = "POET", low = 63, high = 67 },
                },
            },
            {
                name = "WA+PO 세작",
                prepared = true,
                ground = { map = 535, bundle = "국내비밀세작의집" },
                members = {
                    { class = "WARRIOR", low = 80, high = 89, armed = true },
                    { class = "POET", low = 83, high = 89, spells = { "생명의기원", "공력증강" } },
                }
            },
            {
                name = "RO+PO 세작",
                prepared = true,
                ground = { map = 535, bundle = "국내비밀세작의집" },
                members = {
                    { class = "ROGUE", low = 80, high = 89, armed = true },
                    { class = "POET", low = 83, high = 89, spells = { "생명의기원", "공력증강" } },
                }
            },
            {
                name = "WA+PO 흉가",
                prepared = true,
                ground = { map = 572, bundle = "국내성흉가" },
                members = {
                    { class = "WARRIOR", low = 90, high = 99, armed = true },
                    { class = "POET", low = 90, high = 99, spells = { "생명의기원", "공력증강" } },
                }
            },
            {
                name = "RO+PO 흉가",
                prepared = true,
                ground = { map = 572, bundle = "국내성흉가" },
                members = {
                    { class = "ROGUE", low = 90, high = 99, armed = true },
                    { class = "POET", low = 90, high = 99, spells = { "생명의기원", "공력증강" } },
                }
            },
            {
                name = "WA+MA",
                prepared = true,
                ground = {},
                members = {
                    { class = "WARRIOR", low = 63, high = 79, spells = { "건곤대나이" } },
                    { class = "MAGE", low = 60, high = 79, spells = { "공력증강", "마비", "절망", "중독" } },
                }
            },
            {
                name = "MA+PO",
                prepared = true,
                ground = {},
                members = {
                    { class = "MAGE", low = 60, high = 79, spells = { "공력증강", "마비", "절망", "중독" } },
                    { class = "POET", low = 60, high = 79, spells = { "혼마술", "공력증강" } },
                }
            },
            {
                name = "WA40+PO40",
                prepared = true,
                ground = {},
                members = {
                    { class = "WARRIOR", low = 40, high = 49, spells = { "백열장" } },
                    { class = "POET", low = 40, high = 49, spells = { "공력증강", "구름의기원" } },
                }
            },
            {
                name = "watch 63+65",
                drops = true,
                ground = { form = true, map = 22 },
                members = {
                    { class = "WARRIOR", profile = "warrior63" },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "watch 50+65",
                drops = true,
                ground = { form = true, map = 22 },
                members = {
                    { class = "ROGUE", profile = "rogue50" },
                    { class = "POET", profile = "poet65" },
                },
            },
            {
                name = "watch mage60",
                drops = true,
                ground = { form = true, map = 22 },
                members = {
                    { class = "MAGE", profile = "mage60" },
                },
            },
            {
                name = "watch trio",
                drops = true,
                ground = { form = true, map = 22 },
                members = {
                    { class = "WARRIOR", profile = "warrior99" },
                    { class = "ROGUE", profile = "rogue99" },
                    { class = "POET", profile = "poet99" },
                },
            },
            {
                name = "watch mages",
                drops = true,
                ground = { form = true, map = 22 },
                members = {
                    { class = "MAGE", profile = "mage99" },
                    { class = "MAGE", profile = "mage99b" },
                },
            },
            {
                name = "profile wmpp",
                prepared = true,
                drops = true,
                ground = {},
                stock = {
                    { name = "동동주", count = 200, copies = 5 },
                    { name = "노란비서", count = 200 },
                    { name = "홍주", count = 100, copies = 3 },
                    { name = "마법의시약", count = 100 },
                    { name = "팔과탕", count = 50 },
                },
                members = {
                    { class = "WARRIOR", profile = "warrior3" },
                    { class = "MAGE", profile = "mage3" },
                    { class = "POET", profile = "poet4" },
                    { class = "POET", profile = "poet4b" },
                },
            },
            {
                name = "profile mm sky",
                prepared = true,
                drops = true,
                ground = { map = 643, bundle = "천상계제이계" },
                stock = {
                    { name = "동동주", count = 200, copies = 5 },
                    { name = "노란비서", count = 200 },
                    { name = "홍주", count = 100, copies = 3 },
                    { name = "마법의시약", count = 100 },
                    { name = "팔과탕", count = 50 },
                },
                members = {
                    { class = "MAGE", profile = "mage3" },
                    { class = "MAGE", profile = "mage3b" },
                },
            },
            {
                name = "profile mm",
                prepared = true,
                drops = true,
                ground = {},
                stock = {
                    { name = "동동주", count = 200, copies = 5 },
                    { name = "노란비서", count = 200 },
                    { name = "홍주", count = 100, copies = 3 },
                    { name = "마법의시약", count = 100 },
                    { name = "팔과탕", count = 50 },
                },
                members = {
                    { class = "MAGE", profile = "mage3" },
                    { class = "MAGE", profile = "mage3b" },
                },
            },
        },
    },
}
