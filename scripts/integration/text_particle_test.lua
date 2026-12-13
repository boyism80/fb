local CASES = {
    { 'MESSAGE_SPELL_INFLICT', { '검객', '어검술' }, '검객이 어검술을 가합니다.' },
    { 'MESSAGE_SPELL_INFLICT', { '도사', '건곤대나이' }, '도사가 건곤대나이를 가합니다.' },
    { 'MESSAGE_SPELL_CAST', { '백호참' }, '백호참을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '성황령' }, '성황령을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '누리의기원' }, '누리의기원을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '이기어검' }, '이기어검을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '파력무참' }, '파력무참을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '공력증강' }, '공력증강을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '비영사천문' }, '비영사천문을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '무영보법' }, '무영보법을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '혼마술' }, '혼마술을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '투명' }, '투명을 외웠습니다.' },
    { 'MESSAGE_SPELL_CAST', { '야수' }, '야수를 외웠습니다.' },
    { '{|은} 근처에 없습니다.', { '주막' }, '주막은 근처에 없습니다.' },
    { '{|은} 근처에 없습니다.', { '도사' }, '도사는 근처에 없습니다.' },
    { '{|는} 근처에 없습니다.', { '주막' }, '주막은 근처에 없습니다.' },
    { '{|가} 승락함', { '검객' }, '검객이 승락함' },
    { '{|이} 승락함', { '주술사' }, '주술사가 승락함' },
    { '{|를} 받았습니다.', { '도토리' }, '도토리를 받았습니다.' },
    { '{|를} 받았습니다.', { '토끼고기' }, '토끼고기를 받았습니다.' },
    { '{|을} 받았습니다.', { '쌀' }, '쌀을 받았습니다.' },
    { '{|으로} 이동합니다.', { '부여성' }, '부여성으로 이동합니다.' },
    { '{|으로} 이동합니다.', { '고구려' }, '고구려로 이동합니다.' },
    { '{|으로} 이동합니다.', { '마을' }, '마을로 이동합니다.' },
    { '{|로} 이동합니다.', { '국내성' }, '국내성으로 이동합니다.' },
    { '{|과} 함께', { '쌀' }, '쌀과 함께' },
    { '{|과} 함께', { '도토리' }, '도토리와 함께' },
    { '{|이나} 쇠가루', { '금' }, '금이나 쇠가루' },
    { '{|이나} 쇠가루', { '은화' }, '은화나 쇠가루' },
    { '{|으로서} 승급', { '전사' }, '전사로서 승급' },
    { '{|으로서} 승급', { '검객' }, '검객으로서 승급' },
    { '{|으로써} 끝', { '길' }, '길로써 끝' },
    { '{|을} 얻었다.', { '3' }, '3을 얻었다.' },
    { '{|을} 얻었다.', { '2' }, '2를 얻었다.' },
    { '{|을} 얻었다.', { '10' }, '10을 얻었다.' },
    { '{|을} 얻었다.', { '노란비서(2)' }, '노란비서(2)를 얻었다.' },
    { '{|을} 얻었다.', { '[손상]용마제칠검' }, '[손상]용마제칠검을 얻었다.' },
    { '{1|가} {0|을} 가합니다.', { '어검술', '검객' }, '검객이 어검술을 가합니다.' },
    { '{0}으로 {1|을} {2:.1f}개 받았습니다.', { '보상', '노란비서', 1.26 }, '보상으로 노란비서를 1.3개 받았습니다.' },
}

test_suite {
    name      = "Text Particle Test",
    bot_count = 1,

    scenarios = {
        function(ctx)
            local failed = 0
            for _, case in ipairs(CASES) do
                local key, args, expected = case[1], case[2], case[3]
                local ok, actual = pcall(text, key, table.unpack(args))
                if not ok or actual ~= expected then
                    failed = failed + 1
                    log("warn", string.format("particle: %s %s -> %s (expected %s)", key, table.concat(args, ","), tostring(actual), expected))
                end
            end
            if failed > 0 then
                log("fatal", string.format("Text particle test: %d of %d cases wrong", failed, #CASES))
                return false
            end
            return true
        end,
    },
}
