#ifndef __FB_MODEL_TEXT_INL_H__
#define __FB_MODEL_TEXT_INL_H__

#include <concepts>
#include <cstdint>
#include <string>
#include <string_view>
#include <type_traits>
#include <variant>
#include <vector>

namespace fb::model {

using text_arg = std::variant<std::string, int64_t, uint64_t, double, bool>;

const std::string& locale();
std::string        format_text(std::string_view tmpl, const std::vector<text_arg>& args);

inline std::string text_template(std::string_view key, std::string_view loc)
{
    auto k = std::string(key);
    if (table::string->contains(k) == false)
        return k;

    const auto& row       = (*table::string)[k];
    auto        localized = row.texts.find(loc);
    if (localized != row.texts.end() && localized->second.empty() == false)
        return localized->second;

    auto base = row.texts.find("ko");
    return base != row.texts.end() ? base->second : std::string{};
}

inline bool named(std::string_view key, std::string_view value)
{
    return text_template(key, "ko") == value || text_template(key, locale()) == value;
}

inline bool named(std::string_view key, std::string_view value, std::string_view loc)
{
    return text_template(key, loc) == value;
}

template <typename T>
text_arg to_text_arg(T&& value)
{
    using type = std::remove_cvref_t<T>;
    if constexpr (std::is_same_v<type, bool>)
        return value;
    else if constexpr (std::is_same_v<type, char>)
        return std::string(1, value);
    else if constexpr (std::is_enum_v<type>)
        return static_cast<int64_t>(value);
    else if constexpr (std::signed_integral<type>)
        return static_cast<int64_t>(value);
    else if constexpr (std::unsigned_integral<type>)
        return static_cast<uint64_t>(value);
    else if constexpr (std::floating_point<type>)
        return static_cast<double>(value);
    else if constexpr (std::is_convertible_v<T, std::string_view>)
        return std::string(std::string_view(value));
    else
        return std::format("{}", value);
}

template <typename... Args>
std::string text(std::string_view key, Args&&... args)
{
    return format_text(text_template(key, locale()), std::vector<text_arg>{to_text_arg(std::forward<Args>(args))...});
}

} // namespace fb::model

#endif
