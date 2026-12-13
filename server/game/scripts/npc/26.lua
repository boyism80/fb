-- npc: 선후
local spell = require('lib.spell')
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        local spells = {
            ['성황령'] = {
                ['level'] = 0,
                ['desc'] = text('SCRIPT_NPC_26_09125FDC'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['비영사천문'] = {
                ['level'] = 0,
                ['desc'] = text('SCRIPT_NPC_26_E38FEA60'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['누리의기원'] = {
                ['level'] = 5,
                ['desc'] = text('SCRIPT_NPC_26_06BEB7A6'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['바다의기원'] = {
                ['level'] = 6,
                ['desc'] = text('SCRIPT_NPC_26_F7685212'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 20 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 1)] = {
                ['level'] = 12,
                ['desc'] = text('SCRIPT_NPC_26_6E2DC29C'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 20 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['공력증강'] = {
                ['level'] = 14,
                ['desc'] = text('SCRIPT_NPC_26_5C95E024'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 20 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['해독'] = {
                ['level'] = 15,
                ['desc'] = text('SCRIPT_NPC_26_67043198'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '뱀고기', ['count'] = 10 } }
            },
            ['천공의기원'] = {
                ['level'] = 18,
                ['desc'] = text('SCRIPT_NPC_26_2941AACF'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 50 } }
            },
            ['무장'] = {
                ['level'] = 22,
                ['desc'] = text('SCRIPT_NPC_26_6918E5B7'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 60 }, { ['name'] = '뱀고기', ['count'] = 20 } }
            },
            ['보호'] = {
                ['level'] = 24,
                ['desc'] = text('SCRIPT_NPC_26_E180C256'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 80 } }
            },
            ['퇴마주'] = {
                ['level'] = 25,
                ['desc'] = text('SCRIPT_NPC_26_EB1C9CA4'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 60 } }
            },
            ['차폐'] = {
                ['level'] = 27,
                ['desc'] = text('SCRIPT_NPC_26_6CF66F9D'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '자호의가죽', ['count'] = 5 } }
            },
            ['구름의기원'] = {
                ['level'] = 30,
                ['desc'] = text('SCRIPT_NPC_26_4E3E42C1'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 40 }, { ['name'] = '뱀고기', ['count'] = 10 } }
            },
            ['출두'] = {
                ['level'] = 30,
                ['desc'] = text('SCRIPT_NPC_26_4458FCF6'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 50 } }
            },
            ['천공의희원'] = {
                ['level'] = 33,
                ['desc'] = text('SCRIPT_NPC_26_E43AB75A'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 30 } }
            },
            ['귀환'] = {
                ['level'] = 35,
                ['desc'] = text('SCRIPT_NPC_26_2F69192F'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 20 } }
            },
            ['소환'] = {
                ['level'] = 38,
                ['desc'] = text('SCRIPT_NPC_26_30E35ECF'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 70 } }
            },
            ['활력'] = {
                ['level'] = 39,
                ['desc'] = text('SCRIPT_NPC_26_16946B0F'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 50 } }
            },
            ['시력회복'] = {
                ['level'] = 40,
                ['desc'] = text('SCRIPT_NPC_26_2EFEE75E'),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 20 } }
            },
            ['태양의기원'] = {
                ['level'] = 45,
                ['desc'] = text('SCRIPT_NPC_26_A2EB9603'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 20 }, { ['name'] = '웅담', ['count'] = 1 }, { ['name'] = '동동주', ['count'] = 1 } }
            },
            ['파혼술'] = {
                ['level'] = 53,
                ['desc'] = text('SCRIPT_NPC_26_390975B5', id2spell(4009):name()),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 50 } }
            },
            ['구름의희원'] = {
                ['level'] = 55,
                ['desc'] = text('SCRIPT_NPC_26_36B575D7'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 60 }, { ['name'] = '여우모피', ['count'] = 20 } }
            },
            ['심안투영'] = {
                ['level'] = 58,
                ['desc'] = text('SCRIPT_NPC_26_4E244EC3'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '철도', ['count'] = 1 } }
            },
            ['혼마술'] = {
                ['level'] = 60,
                ['desc'] = text('SCRIPT_NPC_26_5E108FAA'),
                ['material'] = { { ['name'] = '금전', ['count'] = 1000 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '호박', ['count'] = 2 } }
            },
            ['공력주입'] = {
                ['level'] = 65,
                ['desc'] = text('SCRIPT_NPC_26_573D3636'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '자호의가죽', ['count'] = 5 } }
            },
            ['소혼강신'] = {
                ['level'] = 68,
                ['desc'] = text('SCRIPT_NPC_26_574135C4'),
                ['material'] = { { ['name'] = '금전', ['count'] = 800 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '자호의가죽', ['count'] = 2 }, { ['name'] = '적호의가죽', ['count'] = 1 } }
            },
            ['지진'] = {
                ['level'] = 74,
                ['desc'] = text('SCRIPT_NPC_26_10E3E5FC'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '호박', ['count'] = 5 } }
            },
            ['태양의희원'] = {
                ['level'] = 80,
                ['desc'] = text('SCRIPT_NPC_26_690BBE64'),
                ['material'] = { { ['name'] = '금전', ['count'] = 800 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '진호박', ['count'] = 1 } }
            },
            ['생명의기원'] = {
                ['level'] = 83,
                ['desc'] = text('SCRIPT_NPC_26_7653F5F1'),
                ['material'] = { { ['name'] = '금전', ['count'] = 5000 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '빨간시약', ['count'] = 1 }, { ['name'] = '진호박', ['count'] = 1 } }
            },
            ['금강불체'] = {
                ['level'] = 85,
                ['desc'] = text('SCRIPT_NPC_26_E77DA7CD'),
                ['material'] = { { ['name'] = '금전', ['count'] = 5000 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '호박', ['count'] = 20 } }
            },
            ['무력화'] = {
                ['level'] = 88,
                ['desc'] = text('SCRIPT_NPC_26_60ABE1F0'),
                ['material'] = { { ['name'] = '금전', ['count'] = 800 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '해골죽장', ['count'] = 1 } }
            },
            ['환마술'] = {
                ['level'] = 95,
                ['desc'] = text('SCRIPT_NPC_26_E2584E50'),
                ['material'] = { { ['name'] = '금전', ['count'] = 27000 }, { ['name'] = '황금호박', ['count'] = 2 } }
            },
            ['사자후도사'] = {
                ['level'] = 99,
                ['desc'] = text('SCRIPT_NPC_26_3F4211FE'),
                ['material'] = { { ['name'] = '금전', ['count'] = 5000 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '진호박', ['count'] = 20 } }
            },
            ['부활'] = {
                ['level'] = 99,
                ['desc'] = text('SCRIPT_NPC_26_44648FAD'),
                ['material'] = { { ['name'] = '금전', ['count'] = 10000 }, { ['name'] = '도토리', ['count'] = 200 }, { ['name'] = '빨간시약', ['count'] = 2 }, { ['name'] = '진호박', ['count'] = 5 } }
            }
        }

        npc.basic_class(me, npc_obj, CLASS.POET, spells)
    end
}
