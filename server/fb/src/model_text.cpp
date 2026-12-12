#include <fb/config.h>
#include <fb/encoding.h>

#include <algorithm>
#include <array>
#include <format>
#include <stdexcept>
#include <string>
#include <utility>
#include <variant>
#include <vector>

namespace fb::model {

using text_arg = std::variant<std::string, int64_t, uint64_t, double, bool>;

const std::string& locale()
{
    static const auto value = fb::get_config_path().empty() ? std::string{"ko"} : fb::config<std::string>("locale", std::string{"ko"});
    return value;
}

std::string format_text(std::string_view tmpl, const std::vector<text_arg>& args)
{
    auto valid_utf8 = [](std::string_view s) {
        for (size_t i = 0; i < s.size();)
        {
            auto c   = static_cast<uint8_t>(s[i]);
            auto len = c < 0x80 ? 1 : (c >> 5) == 0x06 ? 2
                                  : (c >> 4) == 0x0E   ? 3
                                  : (c >> 3) == 0x1E   ? 4
                                                       : 0;
            if (len == 0 || i + static_cast<size_t>(len) > s.size())
                return false;

            for (auto j = 1; j < len; j++)
            {
                if ((static_cast<uint8_t>(s[i + j]) >> 6) != 0x02)
                    return false;
            }

            i += len;
        }

        return true;
    };

    auto decode = [&](std::string_view s) {
        auto u8  = valid_utf8(s) ? std::string(s) : fb::utf8(s);
        auto out = std::u32string{};
        for (size_t i = 0; i < u8.size();)
        {
            auto c   = static_cast<uint8_t>(u8[i]);
            auto len = c < 0x80 ? 1 : (c >> 5) == 0x06 ? 2
                                  : (c >> 4) == 0x0E   ? 3
                                                       : 4;
            auto cp  = len == 1 ? char32_t{c} : char32_t{static_cast<uint8_t>(c & (0xFF >> (len + 1)))};
            for (auto j = 1; j < len && i + static_cast<size_t>(j) < u8.size(); j++)
            {
                cp = (cp << 6) | (static_cast<uint8_t>(u8[i + j]) & 0x3F);
            }

            out.push_back(cp);
            i += len;
        }

        return out;
    };

    auto encode = [](const std::u32string& s) {
        auto out = std::string{};
        for (auto cp : s)
        {
            if (cp < 0x80)
            {
                out.push_back(static_cast<char>(cp));
            }
            else if (cp < 0x800)
            {
                out.push_back(static_cast<char>(0xC0 | (cp >> 6)));
                out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
            }
            else if (cp < 0x10000)
            {
                out.push_back(static_cast<char>(0xE0 | (cp >> 12)));
                out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
                out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
            }
            else
            {
                out.push_back(static_cast<char>(0xF0 | (cp >> 18)));
                out.push_back(static_cast<char>(0x80 | ((cp >> 12) & 0x3F)));
                out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
                out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
            }
        }

        return out;
    };

    auto native_utf8 = valid_utf8(tmpl);

    auto korean_particle = [&](std::string_view value, std::string_view particle) {
        static const auto pairs = std::array<std::pair<std::u32string_view, std::u32string_view>, 15>{
            {
             {U"이", U"가"},
             {U"을", U"를"},
             {U"은", U"는"},
             {U"과", U"와"},
             {U"으로서", U"로서"},
             {U"으로써", U"로써"},
             {U"으로", U"로"},
             {U"이나", U"나"},
             {U"이랑", U"랑"},
             {U"이라고", U"라고"},
             {U"이라", U"라"},
             {U"이며", U"며"},
             {U"이여", U"여"},
             {U"아", U"야"},
             {U"이에요", U"예요"},
             }
        };

        auto wanted = decode(particle);
        auto found  = std::find_if(pairs.begin(), pairs.end(), [&](const auto& pair) {
            return wanted == pair.first || wanted == pair.second;
        });
        if (found == pairs.end())
            throw std::runtime_error(std::format("unknown korean particle in text: {}", tmpl));

        auto chars = decode(value);
        auto last  = char32_t{0};
        for (auto it = chars.rbegin(); it != chars.rend(); it++)
        {
            auto c = *it;
            if ((c >= U'가' && c <= U'힣') || (c >= U'0' && c <= U'9') || (c >= U'a' && c <= U'z') || (c >= U'A' && c <= U'Z'))
            {
                last = c;
                break;
            }
        }

        static const auto digit_coda = std::array<char32_t, 10>{U'ㅇ', U'ㄹ', 0, U'ㅁ', 0, 0, U'ㄱ', U'ㄹ', U'ㄹ', 0};
        auto              coda       = char32_t{0};
        if (last >= U'가' && last <= U'힣')
        {
            auto index = (last - U'가') % 28;
            coda       = index == 0 ? char32_t{0} : index == 8 ? U'ㄹ'
                                                               : U'ㅇ';
        }
        else if (last >= U'0' && last <= U'9')
        {
            coda = digit_coda[last - U'0'];
        }

        auto rieul_exempt = found->first.starts_with(U"으로");
        auto use_first    = coda != 0 && (rieul_exempt == false || coda != U'ㄹ');
        auto chosen       = encode(std::u32string(use_first ? found->first : found->second));
        return native_utf8 ? chosen : fb::cp949(chosen);
    };

    auto out  = std::string{};
    auto next = size_t{0};
    for (size_t i = 0; i < tmpl.size();)
    {
        if (tmpl[i] == '{' && i + 1 < tmpl.size() && tmpl[i + 1] == '{')
        {
            out.push_back('{');
            i += 2;
        }
        else if (tmpl[i] == '}' && i + 1 < tmpl.size() && tmpl[i + 1] == '}')
        {
            out.push_back('}');
            i += 2;
        }
        else if (tmpl[i] == '{')
        {
            auto end = tmpl.find('}', i);
            if (end == std::string_view::npos)
                throw std::runtime_error(std::format("unclosed placeholder in text: {}", tmpl));

            auto body     = tmpl.substr(i + 1, end - i - 1);
            auto bar      = body.find('|');
            auto particle = bar == std::string_view::npos ? std::string_view{} : body.substr(bar + 1);
            auto head     = body.substr(0, bar);
            auto colon    = head.find(':');
            auto spec     = colon == std::string_view::npos ? std::string_view{} : head.substr(colon + 1);
            auto index    = head.substr(0, colon);

            auto position = next++;
            if (index.empty() == false)
                position = static_cast<size_t>(std::stoul(std::string(index)));

            if (position >= args.size())
                throw std::runtime_error(std::format("missing argument {} for text: {}", position, tmpl));

            auto value  = std::visit([&](const auto& arg) {
                return std::vformat(std::format("{{:{}}}", spec), std::make_format_args(arg));
            },
                                    args[position]);
            out        += value;
            if (particle.empty() == false)
                out += korean_particle(value, particle);

            i = end + 1;
        }
        else
        {
            out.push_back(tmpl[i++]);
        }
    }

    return out;
}

} // namespace fb::model
