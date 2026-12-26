#include <fb/game/character.h>

#include <fb/config.h>
#include <fb/execution_context.h>
#include <fb/game/server.h>
#include <fb/logger.h>
#include <macro.h>

#include <array>
#include <chrono>
#include <cstdint>
#include <format>
#include <memory>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using namespace fb::game;

namespace internal_reqs = fb::protocol::internal::request;

character::marriage::marriage(character& owner) :
    _owner(owner),
    _remarriage_after(owner.server.now())
{ }

const std::optional<uint32_t>& character::marriage::spouse_id() const
{
    return this->_spouse_id;
}

const std::string& character::marriage::spouse_name() const
{
    return this->_spouse_name;
}

uint32_t character::marriage::divorce_count() const
{
    return this->_divorce_count;
}

bool character::marriage::remarryable() const
{
    return this->_spouse_id.has_value() == false && this->_owner.server.now() >= this->_remarriage_after;
}

std::optional<std::string> character::marriage::refusal(const character& target) const
{
    auto min_level = static_cast<uint32_t>(fb::model::const_value::marriage::MIN_LEVEL);
    auto map       = this->_owner.map();
    if (this->_spouse_id.has_value())
        return _TEXT(MESSAGE_MARRIAGE_ALREADY);

    if (this->remarryable() == false)
        return _TEXT(MESSAGE_MARRIAGE_WAIT);

    if (this->_owner.level() < min_level)
        return _TEXT(MESSAGE_MARRIAGE_LEVEL, min_level);

    if (&target == &this->_owner)
        return _TEXT(MESSAGE_MARRIAGE_SELF);

    if (this->_owner.thread() != target.thread() || map == nullptr || map != target.map())
        return _TEXT(MESSAGE_MARRIAGE_SAME_PLACE);

    if (this->_owner.world() != target.world())
        return _TEXT(MESSAGE_MARRIAGE_CROSS_SERVER);

    if (this->_owner.gender() == target.gender())
        return _TEXT(MESSAGE_MARRIAGE_SAME_GENDER);

    if (target.marriage._spouse_id.has_value())
        return _TEXT(MESSAGE_MARRIAGE_ALREADY_PARTNER);

    if (target.marriage.remarryable() == false)
        return _TEXT(MESSAGE_MARRIAGE_PARTNER_WAIT);

    if (target.level() < min_level)
        return _TEXT(MESSAGE_MARRIAGE_PARTNER_LEVEL, min_level);

    return std::nullopt;
}

async::task<std::optional<std::string>> character::marriage::marry(std::shared_ptr<character> target)
{
    auto  me     = this->_owner.shared_from_this_as<character>();
    auto& server = me->server;
    auto  locks  = co_await this->lock(*target);
    auto  error  = std::optional<std::string>{};
    try
    {
        error = this->refusal(*target);
        if (error.has_value() == false)
        {
            auto my_after     = this->_remarriage_after;
            auto target_after = target->marriage._remarriage_after;
            auto now          = server.now();

            this->_spouse_id                   = target->id;
            this->_spouse_name                 = target->name();
            this->_remarriage_after            = now;
            target->marriage._spouse_id        = me->id;
            target->marriage._spouse_name      = me->name();
            target->marriage._remarriage_after = now;
            me->update_internal();
            target->update_internal();

            auto refused = std::optional<uint32_t>{};
            try
            {
                auto resp = co_await server.http.post("internal", "/marriage/marry", internal_reqs::Marry{me->world(), me->id, target->id, now.to_string()});
                if (resp.error != static_cast<uint32_t>(ERROR_CODE::NONE))
                    refused = resp.error;
            }
            catch (fb::http_error& e)
            {
                fb::logger::warn("marry request failed: {}", e.what());
                error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
            }

            if (refused.has_value())
            {
                this->_spouse_id = std::nullopt;
                this->_spouse_name.clear();
                this->_remarriage_after = my_after;
                me->update_internal();

                std::ignore = co_await character::container::address(target).enter([target_after](character& other) {
                    other.marriage._spouse_id = std::nullopt;
                    other.marriage._spouse_name.clear();
                    other.marriage._remarriage_after = target_after;
                    other.update_internal();
                });

                error = _TEXT(MESSAGE_UNKNOWN_ERROR_WITH_CODE, refused.value());
            }
        }
    }
    catch (...)
    {
        for (auto& x : locks)
        {
            x->unlock();
        }

        throw;
    }

    for (auto& x : locks)
    {
        x->unlock();
    }

    co_return error;
}

async::task<std::optional<std::string>> character::marriage::divorce()
{
    if (this->_spouse_id.has_value() == false)
        co_return _TEXT(MESSAGE_DIVORCE_NOT_MARRIED);

    auto& server         = this->_owner.server;
    auto  spouse_id      = this->_spouse_id.value();
    auto  spouse_name    = this->_spouse_name;
    auto  spouse_address = server.characters.address(spouse_id);
    auto  hidden         = co_await spouse_address.call([role = this->_owner.role()](character& other) {
        return other.hidden(role);
    });

    if (hidden.value_or(true))
        co_return _TEXT(MESSAGE_DIVORCE_SPOUSE_OFFLINE);

    auto spouse = spouse_address.here();
    if (spouse == nullptr)
        co_return _TEXT(MESSAGE_DIVORCE_SAME_PLACE);

    auto me    = this->_owner.shared_from_this_as<character>();
    auto locks = co_await this->lock(*spouse);
    auto error = std::optional<std::string>{};
    try
    {

        spouse   = spouse_address.here();
        auto map = me->map();
        if (this->_spouse_id != spouse_id)
        {
            error = _TEXT(MESSAGE_DIVORCE_NOT_MARRIED);
        }
        else if (spouse == nullptr || map == nullptr || map != spouse->map())
        {
            error = _TEXT(MESSAGE_DIVORCE_SAME_PLACE);
        }
        else
        {
            auto my_after     = this->_remarriage_after;
            auto spouse_after = spouse->marriage._remarriage_after;
            auto after        = server.now();
            after.add_days(7);

            for (auto* x : {&this->_owner, spouse.get()})
            {
                x->marriage._spouse_id = std::nullopt;
                x->marriage._spouse_name.clear();
                x->marriage._remarriage_after = after;
                x->marriage._divorce_count++;
                x->update_internal();
            }

            auto refused = std::optional<uint32_t>{};
            try
            {
                auto resp = co_await server.http.post("internal", "/marriage/divorce", internal_reqs::Divorce{me->world(), me->id, spouse_id, after.to_string()});
                if (resp.error != static_cast<uint32_t>(ERROR_CODE::NONE))
                    refused = resp.error;
            }
            catch (fb::http_error& e)
            {
                fb::logger::warn("divorce request failed: {}", e.what());
                error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
            }

            if (refused.has_value())
            {
                this->_spouse_id        = spouse_id;
                this->_spouse_name      = spouse_name;
                this->_remarriage_after = my_after;
                this->_divorce_count--;
                me->update_internal();

                std::ignore = co_await spouse_address.enter([spouse_after, id = me->id, name = me->name()](character& other) {
                    other.marriage._spouse_id        = id;
                    other.marriage._spouse_name      = name;
                    other.marriage._remarriage_after = spouse_after;
                    other.marriage._divorce_count--;
                    other.update_internal();
                });

                error = _TEXT(MESSAGE_UNKNOWN_ERROR_WITH_CODE, refused.value());
            }
        }
    }
    catch (...)
    {
        for (auto& x : locks)
        {
            x->unlock();
        }

        throw;
    }

    for (auto& x : locks)
    {
        x->unlock();
    }

    co_return error;
}

void character::marriage::restore(const fb::protocol::internal::Marriage& row)
{
    this->_spouse_id        = row.spouse_id;
    this->_spouse_name      = row.spouse_name;
    this->_remarriage_after = row.remarriage_after.empty() ? this->_owner.server.now() : fb::model::datetime(row.remarriage_after);
    this->_divorce_count    = row.divorce_count;
    this->_owner.update_internal();
}

async::task<bool> character::marriage::ask_visit()
{
    if (fb::config<std::optional<uint32_t>>("world").has_value() == false)
        co_return false;

    auto asked_at   = this->_owner.server.now();
    auto asked      = false;
    this->_asked_at = asked_at;
    try
    {
        auto&& resp = co_await this->_owner.server.http.post("internal",
                                                             "/in-game/ask-visit",
                                                             internal_reqs::AskVisit{this->_owner.world(), fb::config<uint8_t>("id"), this->_owner.id, this->_owner.name(), this->_spouse_name});
        asked       = resp.error == static_cast<uint32_t>(ERROR_CODE::NONE);
    }
    catch (std::exception& e)
    {
        fb::logger::warn("ask visit request failed: {}", e.what());
    }

    if (asked == false)
    {
        if (this->_asked_at == asked_at)
            this->_asked_at.reset();

        co_return false;
    }

    auto thread = this->_owner.thread();
    if (thread == nullptr)
        co_return true;

    auto address  = character::container::address(this->_owner.shared_from_this_as<character>());
    auto detached = async::propagation::scoped_guard{fb::execution_context::detach({})};
    async::awaitable_then(thread->sleep(std::chrono::milliseconds(VISIT_TIMEOUT_MS)), [address, asked_at, name = this->_spouse_name](auto) mutable {
        address.post([asked_at, name](character& ch) {
            if (ch.marriage._asked_at != asked_at)
                return;

            ch.marriage._asked_at.reset();
            if (ch.transferred() == false)
                ch.message(_TEXT(SCRIPT_ITEM_10529_1B9244A5, name));
        });
    });
    co_return true;
}

async::task<void> character::marriage::answer_visit(uint32_t host, uint32_t uid)
{
    if (this->_spouse_id != uid)
        co_return;

    auto answer  = internal_reqs::AnswerVisit{this->_owner.world(), host, uid, false, 0, 0, 0, 0};
    auto results = co_await this->_owner.script("scripts/item/10529.lua", "on_ask", {});
    if (results.has_value() && results->size() == 4)
    {
        answer.allowed   = true;
        answer.map       = static_cast<uint32_t>(results->at(0).integer());
        answer.x         = static_cast<uint16_t>(results->at(1).integer());
        answer.y         = static_cast<uint16_t>(results->at(2).integer());
        answer.direction = static_cast<uint8_t>(results->at(3).integer());
    }

    try
    {
        std::ignore = co_await this->_owner.server.http.post("internal", "/in-game/answer-visit", answer);
    }
    catch (std::exception& e)
    {
        fb::logger::warn("answer visit request failed: {}", e.what());
    }
}

async::task<void> character::marriage::visit(fb::protocol::internal::response::AnswerVisit answer)
{
    if (this->_asked_at.has_value() == false || (this->_owner.server.now() - this->_asked_at.value()).total_milliseconds() > VISIT_TIMEOUT_MS)
        co_return;

    this->_asked_at.reset();

    auto args = std::vector<fb::lua::value>{};
    if (answer.allowed)
    {
        args.push_back(fb::lua::value::of(static_cast<lua_Number>(answer.map)));
        args.push_back(fb::lua::value::of(static_cast<lua_Number>(answer.x)));
        args.push_back(fb::lua::value::of(static_cast<lua_Number>(answer.y)));
        args.push_back(fb::lua::value::of(static_cast<lua_Number>(answer.direction)));
    }

    std::ignore = co_await this->_owner.script("scripts/item/10529.lua", "on_answer", std::move(args));
}

async::task<std::array<std::shared_ptr<fb::async_shared_mutex>, 2>> character::marriage::lock(character& spouse)
{
    auto locks = this->_owner.id < spouse.id ? std::array{this->_write_lock, spouse.marriage._write_lock} : std::array{spouse.marriage._write_lock, this->_write_lock};
    for (auto& x : locks)
    {
        co_await x->lock();
    }

    co_return locks;
}
