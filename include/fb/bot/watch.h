#ifndef __FB_BOT_WATCH_H__
#define __FB_BOT_WATCH_H__

#include <fb/lua.h>

#include <chrono>
#include <cstdint>
#include <optional>
#include <string>
#include <string_view>
#include <vector>

namespace fb::bot {

class watch
{
public:
    using clock = std::chrono::steady_clock;

    struct rule
    {
        enum class kind : uint8_t
        {
            ALL,
            ANY,
            CHANGED,
            BELOW,
            ABOVE,
            DELTA,
            EQUALS,
            EVERY
        };

        kind                      type  = kind::CHANGED;
        double                    limit = 0;
        std::optional<double>     back;
        fb::lua::value            target;
        std::chrono::milliseconds span{0};
        std::vector<rule>         rules;
    };

    struct change
    {
        uint32_t       id = 0;
        std::string    topic;
        std::string    name;
        std::string    field;
        fb::lua::value value;
    };

    struct verdict
    {
        bool                             pass = false;
        std::optional<clock::time_point> later;
    };

private:
    struct entry
    {
        uint32_t                         id = 0;
        std::string                      topic;
        std::string                      name;
        std::string                      field;
        rule                             when;
        bool                             wake = false;
        std::optional<fb::lua::value>    sent;
        std::optional<clock::time_point> at;
        std::optional<fb::lua::value>    held;
        std::optional<clock::time_point> due;
    };

    std::vector<entry>  _entries;
    std::vector<change> _changes;
    uint32_t            _next    = 1;
    bool                _alarmed = false;

    bool offer(entry& target, const fb::lua::value& value, clock::time_point now);

public:
    static verdict judge(const rule& when, const std::optional<fb::lua::value>& sent, const std::optional<clock::time_point>& at, const fb::lua::value& value, clock::time_point now);

    uint32_t                         subscribe(std::optional<uint32_t> id, std::string topic, std::string name, std::string field, rule when, bool wake, std::optional<clock::time_point> due, clock::time_point now);
    void                             unsubscribe(std::optional<uint32_t> id);
    bool                             empty() const;
    bool                             wakes() const;
    bool                             notify(std::string_view topic, std::string_view name, const fb::lua::value& value, clock::time_point now);
    bool                             flush(clock::time_point now);
    std::optional<clock::time_point> due() const;
    bool                             alarmed() const;
    std::vector<change>              take(clock::time_point now);
};

} // namespace fb::bot

#endif
