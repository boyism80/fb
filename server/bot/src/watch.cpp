#include <fb/bot/watch.h>

#include <algorithm>
#include <cmath>

using namespace fb::bot;

watch::verdict watch::judge(const rule& when, const std::optional<fb::lua::value>& sent, const std::optional<clock::time_point>& at, const fb::lua::value& value, clock::time_point now)
{
    auto number = value.number();
    auto before = sent.has_value() ? sent->number() : std::nullopt;
    switch (when.type)
    {
    case rule::kind::ALL:
    {
        auto result = verdict{true, std::nullopt};
        for (auto& part : when.rules)
        {
            auto judged = judge(part, sent, at, value, now);
            if (judged.pass == false && judged.later.has_value() == false)
                return verdict{};

            if (judged.later.has_value())
                result.later = result.later.has_value() ? std::max(*result.later, *judged.later) : *judged.later;
        }

        if (result.later.has_value())
            result.pass = false;

        return result;
    }

    case rule::kind::ANY:
    {
        auto result = verdict{};
        for (auto& part : when.rules)
        {
            auto judged = judge(part, sent, at, value, now);
            if (judged.pass)
                return verdict{true, std::nullopt};

            if (judged.later.has_value())
                result.later = result.later.has_value() ? std::min(*result.later, *judged.later) : *judged.later;
        }
        return result;
    }

    case rule::kind::CHANGED:
        return verdict{sent.has_value() == false || (*sent == value) == false, std::nullopt};

    case rule::kind::BELOW:
    {
        if (number.has_value() == false || before.has_value() == false)
            return verdict{sent.has_value() == false || (*sent == value) == false, std::nullopt};

        auto low  = *before < when.limit;
        auto next = low ? *number < when.back.value_or(when.limit) : *number < when.limit;
        return verdict{next != low, std::nullopt};
    }

    case rule::kind::ABOVE:
    {
        if (number.has_value() == false || before.has_value() == false)
            return verdict{sent.has_value() == false || (*sent == value) == false, std::nullopt};

        auto high = *before > when.limit;
        auto next = high ? *number > when.back.value_or(when.limit) : *number > when.limit;
        return verdict{next != high, std::nullopt};
    }

    case rule::kind::DELTA:
    {
        if (number.has_value() == false || before.has_value() == false)
            return verdict{sent.has_value() == false || (*sent == value) == false, std::nullopt};

        return verdict{std::abs(*number - *before) >= when.limit, std::nullopt};
    }

    case rule::kind::EQUALS:
        return verdict{sent.has_value() == false || (*sent == when.target) != (value == when.target), std::nullopt};

    case rule::kind::EVERY:
    {
        if (at.has_value() == false || now - *at >= when.span)
            return verdict{true, std::nullopt};

        return verdict{false, *at + when.span};
    }
    }

    return verdict{};
}

bool watch::offer(entry& target, const fb::lua::value& value, clock::time_point now)
{
    auto judged = target.sent.has_value() ? judge(target.when, target.sent, target.at, value, now) : verdict{true, std::nullopt};
    if (judged.pass)
    {
        target.sent = value;
        target.at   = now;
        target.held.reset();
        target.due.reset();
        auto pending = std::find_if(this->_changes.begin(), this->_changes.end(), [&target](const change& kept) {
            return kept.id == target.id;
        });
        if (pending != this->_changes.end())
            pending->value = value;
        else
            this->_changes.push_back(change{target.id, target.topic, target.name, target.field, value});

        this->_alarmed = this->_alarmed || target.wake;
        return target.wake;
    }
    else if (judged.later.has_value())
    {
        target.held = value;
        target.due  = judged.later;
        return false;
    }
    else
    {
        target.held.reset();
        target.due.reset();
        return false;
    }
}

uint32_t watch::subscribe(std::optional<uint32_t> id, std::string topic, std::string name, std::string field, rule when, bool wake, std::optional<clock::time_point> due, clock::time_point now)
{
    auto found = id.has_value() ? std::find_if(this->_entries.begin(), this->_entries.end(), [&id](const entry& kept) {
        return kept.id == *id;
    })
                                : this->_entries.end();
    if (found == this->_entries.end())
    {
        auto& added = this->_entries.emplace_back();
        added.id    = this->_next++;
        found       = std::prev(this->_entries.end());
    }

    found->topic = std::move(topic);
    found->name  = std::move(name);
    found->field = std::move(field);
    found->when  = std::move(when);
    found->wake  = wake;
    if (due.has_value())
    {
        found->sent.reset();
        found->at.reset();
        found->held = fb::lua::value::of(static_cast<lua_Number>(found->id));
        found->due  = due;
    }

    if (found->held.has_value() && found->due.has_value() && *found->due <= now)
        this->flush(now);

    return found->id;
}

void watch::unsubscribe(std::optional<uint32_t> id)
{
    if (id.has_value())
    {
        std::erase_if(this->_entries, [&id](const entry& kept) {
            return kept.id == *id;
        });
        std::erase_if(this->_changes, [&id](const change& kept) {
            return kept.id == *id;
        });
    }
    else
    {
        this->_entries.clear();
        this->_changes.clear();
        this->_alarmed = false;
    }
}

bool watch::empty() const
{
    return this->_entries.empty();
}

bool watch::wakes() const
{
    return std::any_of(this->_entries.begin(), this->_entries.end(), [](const entry& kept) {
        return kept.wake;
    });
}

bool watch::notify(std::string_view topic, std::string_view name, const fb::lua::value& value, clock::time_point now)
{
    auto wake = false;
    for (auto& kept : this->_entries)
    {
        if (kept.topic != topic || kept.name != name)
            continue;

        auto field = kept.field.empty() ? &value : value.find(kept.field);
        wake       = this->offer(kept, field != nullptr ? *field : fb::lua::value{}, now) || wake;
    }
    return wake;
}

bool watch::flush(clock::time_point now)
{
    auto wake = false;
    for (auto& kept : this->_entries)
    {
        if (kept.held.has_value() && kept.due.has_value() && *kept.due <= now)
        {
            auto held = *kept.held;
            wake      = this->offer(kept, held, now) || wake;
        }
    }
    return wake;
}

std::optional<watch::clock::time_point> watch::due() const
{
    auto result = std::optional<clock::time_point>{};
    for (auto& kept : this->_entries)
    {
        if (kept.wake && kept.held.has_value() && kept.due.has_value())
            result = result.has_value() ? std::min(*result, *kept.due) : *kept.due;
    }
    return result;
}

bool watch::alarmed() const
{
    return this->_alarmed;
}

std::vector<watch::change> watch::take(clock::time_point now)
{
    this->flush(now);
    auto result    = std::move(this->_changes);
    this->_changes = {};
    this->_alarmed = false;
    return result;
}
