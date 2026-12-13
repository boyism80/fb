-- npc: 마서
local spell = require('lib.spell')
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        local spells = {
            ['성황령'] = {
                ['level'] = 0,
                ['desc'] = text('SCRIPT_NPC_20_09125FDC'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['비영사천문'] = {
                ['level'] = 0,
                ['desc'] = text('SCRIPT_NPC_20_AA76994D'),
                ['material'] = { { ['name'] = '도토리', ['count'] = 10 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['누리의기원'] = {
                ['level'] = 8,
                ['desc'] = text('SCRIPT_NPC_20_6C875399'),
                ['material'] = { { ['name'] = '금전', ['count'] = 30 }, { ['name'] = '도토리', ['count'] = 70 } }
            },
            ['대지의기원'] = {
                ['level'] = 12,
                ['desc'] = text('SCRIPT_NPC_20_36904500'),
                ['material'] = { { ['name'] = '금전', ['count'] = 40 }, { ['name'] = '도토리', ['count'] = 70 } }
            },
            ['누리의빛'] = {
                ['level'] = 12,
                ['desc'] = text('SCRIPT_NPC_20_314E4CEF'),
                ['material'] = { { ['name'] = '금전', ['count'] = 50 }, { ['name'] = '도토리', ['count'] = 50 } }
            },
            ['금수'] = {
                ['level'] = 14,
                ['desc'] = text('SCRIPT_NPC_20_86B4C1BF', id2mob(6):name(), id2mob(7):name()),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['누리의힘'] = {
                ['level'] = 15,
                ['desc'] = text('SCRIPT_NPC_20_2451DC41'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '뱀고기', ['count'] = 20 } }
            },
            ['대지의빛'] = {
                ['level'] = 17,
                ['desc'] = text('SCRIPT_NPC_20_208D4148'),
                ['material'] = { { ['name'] = '금전', ['count'] = 150 }, { ['name'] = '도토리', ['count'] = 70 }, { ['name'] = '뱀고기', ['count'] = 30 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 1)] = {
                ['level'] = 18,
                ['desc'] = text('SCRIPT_NPC_20_0A10919F'),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 30 } }
            },
            ['동해의기원'] = {
                ['level'] = 20,
                ['desc'] = text('SCRIPT_NPC_20_FD8C89E1'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '호랑이고기', ['count'] = 5 } }
            },
            ['무영보법'] = {
                ['level'] = 24,
                ['desc'] = text('SCRIPT_NPC_20_9B9B77CF'),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '토끼고기', ['count'] = 10 } }
            },
            ['경수'] = {
                ['level'] = 25,
                ['desc'] = text('SCRIPT_NPC_20_999149C4', id2mob(1):name()),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '호랑이고기', ['count'] = 10 } }
            },
            ['바다의빛'] = {
                ['level'] = 28,
                ['desc'] = text('SCRIPT_NPC_20_76A77428'),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '호랑이고기', ['count'] = 20 } }
            },
            ['이중공격'] = {
                ['level'] = 30,
                ['desc'] = text('SCRIPT_NPC_20_A356BA22'),
                ['material'] = { { ['name'] = '금전', ['count'] = 300 }, { ['name'] = '도토리', ['count'] = 150 }, { ['name'] = '호랑이고기', ['count'] = 30 } }
            },
            ['야수'] = {
                ['level'] = 33,
                ['desc'] = text('SCRIPT_NPC_20_95AA45CB'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '여우모피', ['count'] = 10 } }
            },
            ['투명'] = {
                ['level'] = 34,
                ['desc'] = text('SCRIPT_NPC_20_14CEFA56'),
                ['material'] = { { ['name'] = '금전', ['count'] = 400 }, { ['name'] = '도토리', ['count'] = 200 }, { ['name'] = '호랑이고기', ['count'] = 20 }, { ['name'] = '철도', ['count'] = 1 } }
            },
            ['출두'] = {
                ['level'] = 35,
                ['desc'] = text('SCRIPT_NPC_20_ECEC147A'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '호랑이고기', ['count'] = 10 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 2)] = {
                ['level'] = 36,
                ['desc'] = text('SCRIPT_NPC_20_EAFFBBE8'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 50 }, { ['name'] = '호랑이고기', ['count'] = 10 } }
            },
            ['비영승보'] = {
                ['level'] = 38,
                ['desc'] = text('SCRIPT_NPC_20_219053D6'),
                ['material'] = { { ['name'] = '금전', ['count'] = 400 }, { ['name'] = '도토리', ['count'] = 180 }, { ['name'] = '호랑이고기', ['count'] = 40 } }
            },
            ['맹수'] = {
                ['level'] = 40,
                ['desc'] = text('SCRIPT_NPC_20_436F76D0', id2mob(613):name()),
                ['material'] = { { ['name'] = '금전', ['count'] = 400 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '웅담', ['count'] = 20 }, { ['name'] = '호랑이고기', ['count'] = 20 } }
            },
            ['망각'] = {
                ['level'] = 43,
                ['desc'] = text('SCRIPT_NPC_20_A9DADA57'),
                ['material'] = { { ['name'] = '금전', ['count'] = 400 }, { ['name'] = '도토리', ['count'] = 80 }, { ['name'] = '웅담', ['count'] = 20 }, { ['name'] = '호랑이고기', ['count'] = 20 } }
            },
            ['귀환'] = {
                ['level'] = 45,
                ['desc'] = text('SCRIPT_NPC_20_FA51FF63'),
                ['material'] = { { ['name'] = '금전', ['count'] = 100 }, { ['name'] = '도토리', ['count'] = 100 } }
            },
            ['천공의기원'] = {
                ['level'] = 48,
                ['desc'] = text('SCRIPT_NPC_20_F8EC15D7'),
                ['material'] = { { ['name'] = '금전', ['count'] = 200 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '웅담', ['count'] = 10 } }
            },
            ['필살검무'] = {
                ['level'] = 50,
                ['desc'] = text('SCRIPT_NPC_20_5B520B49'),
                ['material'] = { { ['name'] = '금전', ['count'] = 1000 }, { ['name'] = '도토리', ['count'] = 200 }, { ['name'] = '철도', ['count'] = 1 }, { ['name'] = '자호의가죽', ['count'] = 10 } }
            },
            ['소환'] = {
                ['level'] = 53,
                ['desc'] = text('SCRIPT_NPC_20_DB06266C'),
                ['material'] = { { ['name'] = '금전', ['count'] = 500 }, { ['name'] = '도토리', ['count'] = 100 }, { ['name'] = '자호의가죽', ['count'] = 2 } }
            },
            ['삼중공격'] = {
                ['level'] = 56,
                ['desc'] = text('SCRIPT_NPC_20_D01EC507'),
                ['material'] = { { ['name'] = '금전', ['count'] = 1000 }, { ['name'] = '도토리', ['count'] = 180 }, { ['name'] = '야월도', ['count'] = 1 }, { ['name'] = '자호의가죽', ['count'] = 20 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 3)] = {
                ['level'] = 58,
                ['desc'] = text('SCRIPT_NPC_20_02AB7BF8'),
                ['material'] = { { ['name'] = '금전', ['count'] = 800 }, { ['name'] = '도토리', ['count'] = 130 } }
            },
            ['노획'] = {
                ['level'] = 65,
                ['desc'] = text('SCRIPT_NPC_20_7AB8190E'),
                ['material'] = { { ['name'] = '금전', ['count'] = 2000 }, { ['name'] = '도토리', ['count'] = 130 }, { ['name'] = '철검', ['count'] = 1 } }
            },
            [spell.divine_beast_spell(me:divine_beast(), 4)] = {
                ['level'] = 75,
                ['desc'] = text('SCRIPT_NPC_20_600954BB'),
                ['material'] = { { ['name'] = '금전', ['count'] = 4000 }, { ['name'] = '도토리', ['count'] = 180 }, { ['name'] = '철단도', ['count'] = 1 }, { ['name'] = '호박', ['count'] = 5 } }
            },
            ['흡성대법'] = {
                ['level'] = 80,
                ['desc'] = text('SCRIPT_NPC_20_CBC6EA5E'),
                ['material'] = { { ['name'] = '금전', ['count'] = 5000 }, { ['name'] = '도토리', ['count'] = 190 }, { ['name'] = '진호박', ['count'] = 10 } }
            },
            ['운기'] = {
                ['level'] = 90,
                ['desc'] = text('SCRIPT_NPC_20_44A0C0EE'),
                ['material'] = { { ['name'] = '금전', ['count'] = 5000 }, { ['name'] = '도토리', ['count'] = 190 }, { ['name'] = '진호박', ['count'] = 10 } }
            },
            ['사자후도적'] = {
                ['level'] = 99,
                ['desc'] = text('SCRIPT_NPC_20_7B635907'),
                ['material'] = { { ['name'] = '금전', ['count'] = 5000 }, { ['name'] = '도토리', ['count'] = 200 }, { ['name'] = '진호박', ['count'] = 20 } }
            },
            ['분신'] = {
                ['level'] = 99,
                ['desc'] = text('SCRIPT_NPC_20_AD6FF16B'),
                ['material'] = { { ['name'] = '금전', ['count'] = 6000 }, { ['name'] = '도토리', ['count'] = 200 }, { ['name'] = '진호박', ['count'] = 20 }, { ['name'] = '가시철단도', ['count'] = 1 } }
            }
        }

        npc.basic_class(me, npc_obj, CLASS.ROGUE, spells)
    end
}
