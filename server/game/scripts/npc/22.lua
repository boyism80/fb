-- npc: 예백
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        local spells = {
            ['성황령'] = {
                ['level'] = 0,
                ['desc'] = text('SCRIPT_NPC_22_09125FDC'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['비영사천문'] = {
                ['level'] = 0,
                ['desc'] = text('SCRIPT_NPC_22_E38FEA60'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['누리의기원'] = {
                ['level'] = 10,
                ['desc'] = text('SCRIPT_NPC_22_569ED117'),
                ['material'] = { { ['name'] = '금전', ['count'] = 30 }, { ['name'] = '도토리', ['count'] = 70 } }
            },
            ['대지의기원'] = {
                ['level'] = 15,
                ['desc'] = text('SCRIPT_NPC_22_86272FB0'),
                ['material'] = { { ['name'] = '금전', ['count'] = 40 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '사슴고기', ['count'] = 20 } }
            },
            ['이중공격'] = {
                ['level'] = 18,
                ['desc'] = text('SCRIPT_NPC_22_90A7A1FF'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 80 } }
            },
            ['신의축복'] = {
                ['level'] = 23,
                ['desc'] = text('SCRIPT_NPC_22_F03E2684'),
                ['material'] = { { ['name'] = '금전', ['count'] = 80 }, { ['name'] = '도토리', ['count'] = 80 } }
            },
            ['후면공격'] = {
                ['level'] = 25,
                ['desc'] = text('SCRIPT_NPC_22_DA4C8B89'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '뱀고기', ['count'] = 20 } }
            },
            ['측면공격'] = {
                ['level'] = 30,
                ['desc'] = text('SCRIPT_NPC_22_DE2A8FB9'),
                ['material'] = { { ['name'] = '금전', ['count'] = 150 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '뱀고기', ['count'] = 20 } }
            },
            ['삼중공격'] = {
                ['level'] = 32,
                ['desc'] = text('SCRIPT_NPC_22_DBFAEEFD'),
                ['material'] = { { ['name'] = '금전', ['count'] = 300 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '호랑이고기', ['count'] = 15 } }
            },
            ['하늘의기원'] = {
                ['level'] = 35,
                ['desc'] = text('SCRIPT_NPC_22_7E17F44C'),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '웅담', ['count'] = 30 } }
            },
            ['신검합일'] = {
                ['level'] = 45,
                ['desc'] = text('SCRIPT_NPC_22_FA506ECD'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '여우모피', ['count'] = 10 }, { ['name'] = '철도', ['count'] = 1 } }
            },
            ['백호령'] = {
                ['level'] = 50,
                ['desc'] = text('SCRIPT_NPC_22_5D5C425E', id2mob(613):name()),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '자호의가죽', ['count'] = 2 } }
            },
            ['유인'] = {
                ['level'] = 54,
                ['desc'] = text('SCRIPT_NPC_22_ECCEEDD7'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '자호의가죽', ['count'] = 2 } }
            },
            ['사중공격'] = {
                ['level'] = 62,
                ['desc'] = text('SCRIPT_NPC_22_79BB72E1'),
                ['material'] = { { ['name'] = '금전', ['count'] = 900 }, { ['name'] = '도토리', ['count'] = 80 } }
            },
            ['건곤대나이'] = {
                ['level'] = 63,
                ['desc'] = text('SCRIPT_NPC_22_31EE35BA'),
                ['material'] = { { ['name'] = '금전', ['count'] = 1500 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '현철중검', ['count'] = 2 }, { ['name'] = '호박', ['count'] = 20 } }
            },
            ['검신검귀'] = {
                ['level'] = 65,
                ['desc'] = text('SCRIPT_NPC_22_6B2D332D'),
                ['material'] = { { ['name'] = '금전', ['count'] = 1500 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '철도', ['count'] = 1 }, { ['name'] = '자호의가죽', ['count'] = 20 } }
            },
            ['대력검신'] = {
                ['level'] = 78,
                ['desc'] = text('SCRIPT_NPC_22_6B2D332D'),
                ['material'] = { { ['name'] = '금전', ['count'] = 3000 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '현철중검', ['count'] = 1 }, { ['name'] = '호박', ['count'] = 10 } }
            },
            ['오중공격'] = {
                ['level'] = 80,
                ['desc'] = text('SCRIPT_NPC_22_18AC0C4D'),
                ['material'] = { { ['name'] = '금전', ['count'] = 3500 }, { ['name'] = '도토리', ['count'] = 100 } }
            },
            ['사자후전사'] = {
                ['level'] = 99,
                ['desc'] = text('SCRIPT_NPC_22_AE2B7C23'),
                ['material'] = { { ['name'] = '금전', ['count'] = 5000 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '진호박', ['count'] = 20 } }
            },
            ['동귀어진'] = {
                ['level'] = 99,
                ['desc'] = text('SCRIPT_NPC_22_7C1209C8'),
                ['material'] = { { ['name'] = '금전', ['count'] = 10000 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '환두대도', ['count'] = 1 }, { ['name'] = '진호박', ['count'] = 20 } }
            }
        }

        npc.basic_class(me, npc_obj, CLASS.WARRIOR, spells)
    end
}
