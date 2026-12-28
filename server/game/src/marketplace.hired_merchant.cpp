#include <fb/game/marketplace.h>

#include <fb/game/character.h>
#include <fb/game/hired_merchant.h>
#include <fb/game/server.h>
#include <fb/http_client.h>
#include <fb/logger.h>
#include <fb/model/model.h>
#include <fb/protocol/flatbuffer/protocol.h>
#include <macro.h>

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <exception>
#include <format>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <tuple>
#include <utility>
#include <vector>

using namespace fb::game;
using ERROR_CODE = fb::model::enum_value::ERROR_CODE;

namespace mp      = fb::protocol::marketplace;
namespace mp_reqs = mp::request;
namespace mp_resp = mp::response;

namespace {

// Other NPCs and exits must be at least this many tiles away.
constexpr int MERCHANT_SPACE = 2;

bool placeable(const fb::game::map& map, const character& owner, const fb::model::point16_t& position)
{
    if (map.movable(owner, position) == false)
        return false;

    // Characters must be able to walk around the merchant, and it must not block an exit.
    for (auto dx = -MERCHANT_SPACE; dx <= MERCHANT_SPACE; dx++)
    {
        for (auto dy = -MERCHANT_SPACE; dy <= MERCHANT_SPACE; dy++)
        {
            auto near = fb::model::point16_t(static_cast<uint16_t>(position.x + dx), static_cast<uint16_t>(position.y + dy));
            if (map.in_ground(near) == false)
                return false;

            if (map.warpable(near) != nullptr)
                return false;

            if (std::abs(dx) <= 1 && std::abs(dy) <= 1 && map.blocked(near.x, near.y))
                return false;
        }
    }

    auto npcs = map.nears(position, OBJECT_TYPE::NPC);
    return std::none_of(npcs.begin(), npcs.end(), [&position](const auto& npc) {
        return std::abs(npc->x() - position.x) <= MERCHANT_SPACE && std::abs(npc->y() - position.y) <= MERCHANT_SPACE;
    });
}

template <typename Request>
async::task<typename response_of<Request>::type> send_request(character& owner, std::string path, Request body)
{
    auto resp = typename response_of<Request>::type{};
    try
    {
        resp = co_await owner.server.http.post("marketplace", path, body);
    }
    catch (const fb::http_error& e)
    {
        fb::logger::warn("{} failed: {}", path, e.what());
        throw std::runtime_error(_TEXT(MESSAGE_HIRED_MERCHANT_UNCONFIRMED));
    }

    co_return resp;
}

} // namespace

async::task<void> marketplace::hire_merchant(bool contract)
{
    auto weak = this->_owner.weak_from_this_as<fb::game::character>();
    auto map  = this->_owner.map();
    if (map == nullptr)
        throw std::runtime_error(_TEXT(MESSAGE_HIRED_MERCHANT_BAD_PLACE));

    auto position = this->_owner.front_position();
    if (map->is_instance() || placeable(*map, this->_owner, position) == false)
        throw std::runtime_error(_TEXT(MESSAGE_HIRED_MERCHANT_BAD_PLACE));

    auto parts = std::vector<fb::game::items::escrow_part>{};
    if (contract)
    {
        auto item_table = fb::model::table::item;
        auto slot       = this->_owner.items.index(item_table[fb::model::const_value::hired_merchant::contract]);
        if (slot == 0xFF)
            throw std::runtime_error(_TEXT(MESSAGE_HIRED_MERCHANT_NO_CONTRACT));

        parts.push_back({slot, 1});
    }

    // The contract stays in escrow until the marketplace says whether the merchant was hired.
    auto added = this->_owner.unsettled.add(UNSETTLED_TYPE::HIRE_MERCHANT, 0, 0, parts);
    if (added.has_value() == false)
        throw std::runtime_error(_TEXT(MESSAGE_HIRED_MERCHANT_NO_CONTRACT));

    auto merchant       = mp::Merchant{};
    merchant.id         = added.value();
    merchant.owner_id   = this->_owner.id;
    merchant.owner_name = this->_owner.name();
    merchant.map        = map->model().id;
    merchant.x          = position.x;
    merchant.y          = position.y;
    merchant.direction  = static_cast<uint8_t>(DIRECTION::BOTTOM);

    auto& server   = this->_owner.server;
    auto  world    = this->_owner.world();
    auto  deadline = std::chrono::duration_cast<std::chrono::milliseconds>((std::chrono::system_clock::now() + REQUEST_TTL).time_since_epoch()).count();
    auto  error    = std::optional<ERROR_CODE>{};
    try
    {
        auto&& resp = co_await server.http.post("marketplace", "/marketplace/merchant/hire", mp_reqs::HireMerchant{world, merchant, deadline});
        error       = static_cast<ERROR_CODE>(resp.error);
    }
    catch (const std::exception& e)
    {
        fb::logger::warn("hire merchant {} failed: {}", merchant.id, e.what());
    }

    if (error == ERROR_CODE::NONE)
        server.hired_merchants.spawn(merchant);

    if (weak.expired())
        throw std::runtime_error(_TEXT(MESSAGE_MARKETPLACE_CHARACTER_EXPIRED));

    if (error == ERROR_CODE::NONE)
    {
        this->_owner.unsettled.confirm(merchant.id);
    }
    else if (error == ERROR_CODE::HIRED_MERCHANT_ALREADY_EXISTS || error == ERROR_CODE::MARKETPLACE_REQUEST_EXPIRED)
    {
        this->_owner.unsettled.refuse(merchant.id);
        throw std::runtime_error(rejection_message(error.value(), _TEXT(MESSAGE_HIRED_MERCHANT_UNCONFIRMED)));
    }
    else
    {
        this->_owner.unsettled.leave(merchant.id);
        throw std::runtime_error(_TEXT(MESSAGE_HIRED_MERCHANT_PENDING));
    }
}

async::task<void> marketplace::settle_hire(uint64_t merchant_id)
{
    if (this->_owner.unsettled.find(merchant_id) == nullptr)
        co_return;

    auto weak           = this->_owner.weak_from_this_as<fb::game::character>();
    auto world          = this->_owner.world();
    auto merchant       = mp::Merchant{};
    merchant.id         = merchant_id;
    merchant.owner_id   = this->_owner.id;
    merchant.owner_name = this->_owner.name();

    auto created = std::optional<bool>{};
    try
    {
        auto&& resp = co_await this->_owner.server.http.post("marketplace", "/marketplace/merchant/abort-hire", mp_reqs::AbortHireMerchant{world, merchant});
        if (resp.error == 0)
            created = resp.created;
        else
            fb::logger::warn("abort-hire {} failed: {}", merchant_id, resp.error);
    }
    catch (const std::exception& e)
    {
        fb::logger::warn("abort-hire {} failed: {}", merchant_id, e.what());
    }

    if (weak.expired() || created.has_value() == false)
        co_return;

    // A merchant that was hired after all appears with the next refresh.
    if (created.value())
        this->_owner.unsettled.confirm(merchant_id);
    else
        this->_owner.unsettled.refuse(merchant_id);
}

async::task<marketplace::merchant> marketplace::open_merchant(uint64_t merchant_id)
{
    auto resp = co_await send_request(this->_owner, "/marketplace/merchant/open", mp_reqs::OpenMerchant{this->_owner.id, merchant_id});
    if (resp.error != 0 || resp.merchant.has_value() == false)
        throw std::runtime_error(rejection_message(static_cast<ERROR_CODE>(resp.error), _TEXT(MESSAGE_HIRED_MERCHANT_UNCONFIRMED)));

    auto result = merchant{
        .owner_id       = resp.merchant->owner_id,
        .money          = resp.merchant->money,
        .locked         = resp.merchant->locked,
        .expire_seconds = resp.merchant->expire_seconds,
        .listings       = {},
    };

    for (const auto& row : resp.listings)
    {
        result.listings.push_back(listing{
            .id        = row.id,
            .seller_id = row.seller_id,
            .item_data = {.owner = row.item.owner, .model = row.item.model, .count = row.item.count, .durability = row.item.durability, .custom_name = row.item.custom_name},
            .price     = row.price,
            .state     = static_cast<uint8_t>(row.state),
        });
    }

    co_return result;
}

async::task<void> marketplace::show_merchant(uint32_t oid, uint64_t merchant_id)
{
    auto weak  = this->_owner.weak_from_this_as<fb::game::character>();
    auto state = co_await this->open_merchant(merchant_id);
    if (weak.expired())
        co_return;

    auto cells        = static_cast<size_t>(fb::model::const_value::hired_merchant::cells);
    auto entries      = std::vector<fb::protocol::game::response::hired_merchant_entry>{};
    auto items        = fb::model::table::item;
    this->_window_oid = oid;
    this->_window_listings.clear();
    for (const auto& row : state.listings)
    {
        if (entries.size() >= cells || items->contains(row.item_data.model) == false)
            continue;

        auto& model   = items[row.item_data.model];
        auto  percent = uint8_t{255};
        if (model.attr(ITEM_ATTRIBUTE::EQUIPMENT) && row.item_data.durability.has_value())
        {
            auto max = static_cast<const fb::model::equipment&>(model).durability;
            if (max > 0)
                percent = static_cast<uint8_t>(std::min<uint64_t>(100, uint64_t{row.item_data.durability.value()} * 100 / max));
        }

        // The window knows rows by 32 bits, so it gets the position and the listing id stays here.
        this->_window_listings.push_back(row.id);
        entries.push_back({
            .id      = static_cast<uint32_t>(this->_window_listings.size()),
            .look    = model.look,
            .color   = model.color,
            .name    = row.item_data.custom_name.value_or("").empty() ? model.name : row.item_data.custom_name.value(),
            .percent = percent,
            .count   = row.item_data.count,
            .price   = static_cast<uint32_t>(row.price),
        });
    }

    using window = fb::protocol::game::response::hired_merchant<fb::protocol::CLIENT_VERSION::v651>;
    std::ignore  = this->_owner.send(window(oid, static_cast<uint32_t>(state.money), static_cast<uint8_t>(cells), true, state.expire_seconds, std::move(entries)));
    std::ignore  = this->_owner.send(window(oid, std::format(_TEXT(MESSAGE_HIRED_MERCHANT_NAME), this->_owner.name())));
}

uint64_t marketplace::window_listing(uint32_t oid, uint32_t row) const
{
    if (oid != this->_window_oid || row == 0 || row > this->_window_listings.size())
        throw std::runtime_error(_TEXT(MESSAGE_MARKETPLACE_LISTING_NOT_FOUND));

    return this->_window_listings[row - 1];
}

async::task<void> marketplace::price_merchant_item(uint64_t listing_id, uint64_t price)
{
    auto resp = co_await send_request(this->_owner, "/marketplace/merchant/price", mp_reqs::PriceMerchantItem{this->_owner.id, listing_id, this->_owner.server.ids.next(), price});
    if (resp.error != 0)
        throw std::runtime_error(rejection_message(static_cast<ERROR_CODE>(resp.error), _TEXT(MESSAGE_HIRED_MERCHANT_UNCONFIRMED)));
}

async::task<void> marketplace::withdraw_merchant(uint64_t merchant_id, uint64_t money)
{
    auto resp = co_await send_request(this->_owner, "/marketplace/merchant/withdraw", mp_reqs::WithdrawMerchant{this->_owner.id, merchant_id, money});
    if (static_cast<ERROR_CODE>(resp.error) == ERROR_CODE::MARKETPLACE_INSUFFICIENT_FUNDS)
        throw std::runtime_error(_TEXT(MESSAGE_HIRED_MERCHANT_NOT_ENOUGH_MONEY));

    if (resp.error != 0)
        throw std::runtime_error(rejection_message(static_cast<ERROR_CODE>(resp.error), _TEXT(MESSAGE_HIRED_MERCHANT_UNCONFIRMED)));
}

async::task<void> marketplace::dismiss_merchant(uint64_t merchant_id)
{
    auto& server = this->_owner.server;
    auto  resp   = co_await send_request(this->_owner, "/marketplace/merchant/dismiss", mp_reqs::DismissMerchant{this->_owner.id, merchant_id});
    if (resp.error != 0)
        throw std::runtime_error(rejection_message(static_cast<ERROR_CODE>(resp.error), _TEXT(MESSAGE_HIRED_MERCHANT_UNCONFIRMED)));

    server.hired_merchants.remove(merchant_id);
}
