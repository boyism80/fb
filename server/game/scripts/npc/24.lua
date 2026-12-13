-- npc: 처연
local spell = require('lib.spell')
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        local spells = {
            ['성황령'] = {
                ['level'] = 0,
                ['desc'] = text('SCRIPT_NPC_24_09125FDC'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['비영사천문'] = {
                ['level'] = 0,
                ['desc'] = text('SCRIPT_NPC_24_E38FEA60'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['누리의기원'] = {
                ['level'] = 5,
                ['desc'] = text('SCRIPT_NPC_24_569ED117'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 1)] = {
                ['level'] = 6,
                ['desc'] = text('SCRIPT_NPC_24_1E7B2DA2'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['대지의기원'] = {
                ['level'] = 8,
                ['desc'] = text('SCRIPT_NPC_24_86272FB0'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['무장'] = {
                ['level'] = 10,
                ['desc'] = text('SCRIPT_NPC_24_8462EFD4'),
                ['material'] = { { ['name'] = '금전', ['count'] = 80 }, { ['name'] = '도토리', ['count'] = 60 } }
            },
            ['귀환'] = {
                ['level'] = 13,
                ['desc'] = text('SCRIPT_NPC_24_EFB01781'),
                ['material'] = { { ['name'] = '금전', ['count'] = 50 }, { ['name'] = '도토리', ['count'] = 30 } }
            },
            [spell.divine_beast_area_spell(me:divine_beast(), 1)] = {
                ['level'] = 14,
                ['desc'] = text('SCRIPT_NPC_24_EEC882DF'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 50 } }
            },
            ['바다의기원'] = {
                ['level'] = 16,
                ['desc'] = text('SCRIPT_NPC_24_EEA4F53E'),
                ['material'] = { { ['name'] = '금전', ['count'] = 70 }, { ['name'] = '도토리', ['count'] = 50 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 2)] = {
                ['level'] = 16,
                ['desc'] = text('SCRIPT_NPC_24_8A6E55EB'),
                ['material'] = { { ['name'] = '금전', ['count'] = 50 }, { ['name'] = '도토리', ['count'] = 70 } }
            },
            ['누리의힘'] = {
                ['level'] = 17,
                ['desc'] = text('SCRIPT_NPC_24_3DFBAB46'),
                ['material'] = { { ['name'] = '금전', ['count'] = 50 }, { ['name'] = '도토리', ['count'] = 70 } }
            },
            ['동해의기원'] = {
                ['level'] = 18,
                ['desc'] = text('SCRIPT_NPC_24_C305ABF2'),
                ['material'] = { { ['name'] = '금전', ['count'] = 50 }, { ['name'] = '도토리', ['count'] = 50 } }
            },
            ['대지의힘'] = {
                ['level'] = 19,
                ['desc'] = text('SCRIPT_NPC_24_2869069D'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '뱀고기', ['count'] = 20 } }
            },
            ['출두'] = {
                ['level'] = 20,
                ['desc'] = text('SCRIPT_NPC_24_4458FCF6'),
                ['material'] = { { ['name'] = '금전', ['count'] = 50 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '뱀고기', ['count'] = 20 } }
            },
            ['하늘의기원'] = {
                ['level'] = 23,
                ['desc'] = text('SCRIPT_NPC_24_ADFA7961'),
                ['material'] = { { ['name'] = '금전', ['count'] = 50 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '뱀고기', ['count'] = 10 } }
            },
            [spell.divine_beast_area_spell(me:divine_beast(), 2)] = {
                ['level'] = 24,
                ['desc'] = text('SCRIPT_NPC_24_04195D61'),
                ['material'] = { { ['name'] = '금전', ['count'] = 50 }, { ['name'] = '도토리', ['count'] = 30 }, { ['name'] = '곰가죽', ['count'] = 10 } }
            },
            ['해독'] = {
                ['level'] = 25,
                ['desc'] = text('SCRIPT_NPC_24_5A34F2D7'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 60 }, { ['name'] = '녹용', ['count'] = 10 } }
            },
            ['천공의기원'] = {
                ['level'] = 27,
                ['desc'] = text('SCRIPT_NPC_24_2941AACF'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '녹용', ['count'] = 20 } }
            },
            ['소환'] = {
                ['level'] = 30,
                ['desc'] = text('SCRIPT_NPC_24_30E35ECF'),
                ['material'] = { { ['name'] = '금전', ['count'] = 50 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '뱀고기', ['count'] = 10 } }
            },
            ['활력'] = {
                ['level'] = 31,
                ['desc'] = text('SCRIPT_NPC_24_E926A12D'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 60 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 3)] = {
                ['level'] = 31,
                ['desc'] = text('SCRIPT_NPC_24_EDA74156'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '호랑이고기', ['count'] = 10 } }
            },
            ['보호'] = {
                ['level'] = 32,
                ['desc'] = text('SCRIPT_NPC_24_E180C256'),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '호랑이고기', ['count'] = 20 } }
            },
            ['공력증강'] = {
                ['level'] = 34,
                ['desc'] = text('SCRIPT_NPC_24_BF9A0954'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 100 } }
            },
            ['구름의기원'] = {
                ['level'] = 35,
                ['desc'] = text('SCRIPT_NPC_24_4E3E42C1'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '웅담', ['count'] = 10 }, { ['name'] = '여우모피', ['count'] = 10 } }
            },
            [spell.divine_beast_area_spell(me:divine_beast(), 3)] = {
                ['level'] = 36,
                ['desc'] = text('SCRIPT_NPC_24_04195D61'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '여우모피', ['count'] = 10 } }
            },
            ['야수'] = {
                ['level'] = 40,
                ['desc'] = text('SCRIPT_NPC_24_739E8553'),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '여우모피', ['count'] = 1 } }
            },
            ['퇴마주'] = {
                ['level'] = 43,
                ['desc'] = text('SCRIPT_NPC_24_16D5E47F'),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '여우모피', ['count'] = 10 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 4)] = {
                ['level'] = 45,
                ['desc'] = text('SCRIPT_NPC_24_71FEEF6B'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '철도', ['count'] = 1 } }
            },
            ['맹수'] = {
                ['level'] = 50,
                ['desc'] = text('SCRIPT_NPC_24_E27C83EF', id2mob(613):name()),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 70 } }
            },
            ['중독'] = {
                ['level'] = 53,
                ['desc'] = text('SCRIPT_NPC_24_1E2BE316'),
                ['material'] = { { ['name'] = '금전', ['count'] = 2000 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '좋은뱀고기', ['count'] = 1 } }
            },
            ['저주'] = {
                ['level'] = 55,
                ['desc'] = text('SCRIPT_NPC_24_F5BDE055'),
                ['material'] = { { ['name'] = '금전', ['count'] = 250 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '자호의가죽', ['count'] = 10 } }
            },
            ['마비'] = {
                ['level'] = 58,
                ['desc'] = text('SCRIPT_NPC_24_04C3DF7A'),
                ['material'] = { { ['name'] = '금전', ['count'] = 300 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '자호의가죽', ['count'] = 10 } }
            },
            ['절망'] = {
                ['level'] = 60,
                ['desc'] = text('SCRIPT_NPC_24_3583490E'),
                ['material'] = { { ['name'] = '금전', ['count'] = 400 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '호박', ['count'] = 1 } }
            },
            [spell.divine_beast_area_spell(me:divine_beast(), 4)] = {
                ['level'] = 62,
                ['desc'] = text('SCRIPT_NPC_24_D01CF047'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '호박', ['count'] = 1 } }
            },
            ['혼돈'] = {
                ['level'] = 65,
                ['desc'] = text('SCRIPT_NPC_24_8BFFBA10'),
                ['material'] = { { ['name'] = '금전', ['count'] = 600 }, { ['name'] = '도토리', ['count'] = 90 }, { ['name'] = '호박', ['count'] = 2 }, { ['name'] = '해골죽장', ['count'] = 1 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 5)] = {
                ['level'] = 74,
                ['desc'] = text('SCRIPT_NPC_24_6EF492A4'),
                ['material'] = { { ['name'] = '금전', ['count'] = 2000 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '진호박', ['count'] = 1 } }
            },
            [spell.divine_beast_area_spell(me:divine_beast(), 5)] = {
                ['level'] = 85,
                ['desc'] = text('SCRIPT_NPC_24_04195D61'),
                ['material'] = { { ['name'] = '금전', ['count'] = 2000 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '진호박', ['count'] = 2 } }
            },
            ['사자후술사'] = {
                ['level'] = 99,
                ['desc'] = text('SCRIPT_NPC_24_AE2B7C23'),
                ['material'] = { { ['name'] = '금전', ['count'] = 5000 }, { ['name'] = '도토리', ['count'] = 100 } }
            },
            ['헬파이어'] = {
                ['level'] = 99,
                ['desc'] = text('SCRIPT_NPC_24_A115B969'),
                ['material'] = { { ['name'] = '금전', ['count'] = 5000 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '진호박', ['count'] = 10 }, { ['name'] = '대마령봉', ['count'] = 1 } }
            }
        }

        npc.basic_class(me, npc_obj, CLASS.MAGE, spells)
    end
}
