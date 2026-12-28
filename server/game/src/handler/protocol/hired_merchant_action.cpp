#include <fb/game/handler/protocol/hired_merchant_action.h>

#include <fb/game/hired_merchant.h>
#include <fb/game/server.h>
#include <macro.h>

#include <cstdint>
#include <exception>
#include <optional>
#include <stdexcept>
#include <string>
#include <tuple>

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> hired_merchant_action<V>::handle(fb::socket<character>& session, game_reqs::hired_merchant_action<V>& request)
{
    using REQ = game_reqs::hired_merchant_action<V>;

    auto ch = session.self();
    if (request.action > REQ::DISMISS)
        co_return true;

    auto map = ch->map();
    if (map == nullptr)
        co_return true;

    auto target   = map->objects[request.token];
    auto merchant = target != nullptr && target->is(OBJECT_TYPE::NPC) ? dynamic_cast<fb::game::hired_merchant*>(&*target) : nullptr;
    if (merchant == nullptr || merchant->owner_id != ch->id || ch->sight(*merchant) == false)
        co_return true;

    // Nothing below may touch the merchant after a wait: it can leave the map meanwhile.
    auto id    = merchant->id;
    auto error = std::optional<std::string>{};
    try
    {
        if (ch->trade != nullptr)
            throw std::runtime_error(_TEXT(MESSAGE_TRADE_BLOCKED_WHILE_TRADING));

        switch (request.action)
        {
        case REQ::ADD:
        {
            auto slot = static_cast<uint8_t>(request.target - 1);
            auto item = ch->items.at(slot);
            if (item == nullptr || request.value == 0 || request.value > item->count())
                throw std::runtime_error(_TEXT(MESSAGE_MARKETPLACE_INSUFFICIENT_ITEM_COUNT));

            std::ignore = co_await ch->marketplace.list(slot, item->model().id, static_cast<uint16_t>(request.value), 0, 0, id);
            break;
        }

        case REQ::WITHDRAW:
            co_await ch->marketplace.withdraw_merchant(id, request.value);
            break;

        case REQ::PRICE:
            co_await ch->marketplace.price_merchant_item(ch->marketplace.window_listing(request.token, request.target), request.value);
            break;

        case REQ::TAKE:
            std::ignore = co_await ch->marketplace.cancel(ch->marketplace.window_listing(request.token, request.target));
            break;

        case REQ::DISMISS:
            co_await ch->marketplace.dismiss_merchant(id);
            co_return true;
        }
    }
    catch (const fb::cancelled&)
    {
        throw;
    }
    catch (const std::exception& e)
    {
        error = e.what();
    }

    if (error.has_value())
        ch->message(error.value());

    // Dismissing never comes here on success: a fill would open the window again.
    if (request.action == REQ::DISMISS)
        co_return true;

    try
    {
        co_await ch->marketplace.show_merchant(request.token, id);
    }
    catch (const fb::cancelled&)
    {
        throw;
    }
    catch (const std::exception& e)
    {
        ch->message(e.what());
    }

    co_return true;
}

template class hired_merchant_action<fb::protocol::CLIENT_VERSION::v550>;
template class hired_merchant_action<fb::protocol::CLIENT_VERSION::v565>;
template class hired_merchant_action<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
