#include <fb/game/hired_merchant.h>

#include <fb/config.h>
#include <fb/game/server.h>
#include <fb/http_client.h>
#include <fb/logger.h>
#include <fb/protocol/flatbuffer/protocol.h>
#include <macro.h>

#include <cstdint>
#include <exception>
#include <format>
#include <memory>
#include <optional>
#include <string>
#include <unordered_set>
#include <utility>
#include <vector>

using namespace fb::game;

namespace mp = fb::protocol::marketplace;

namespace {

// Gray clothes for a merchant that its owner left alone for too long.
constexpr uint8_t LOCKED_COLOR = 2;

} // namespace

hired_merchant::hired_merchant(fb::game::server& server, const fb::model::npc& model, const mp::Merchant& merchant) :
    npc(server, model),
    _name(std::format(_TEXT(MESSAGE_HIRED_MERCHANT_NAME), merchant.owner_name)),
    _locked(merchant.locked),
    id(merchant.id),
    owner_id(merchant.owner_id)
{ }

const std::string& hired_merchant::name() const
{
    return this->_name;
}

uint8_t hired_merchant::color() const
{
    return this->_locked ? LOCKED_COLOR : npc::color();
}

bool hired_merchant::locked() const
{
    return this->_locked;
}

void hired_merchant::locked(bool value)
{
    if (this->_locked == value)
        return;

    this->_locked = value;
    this->update_external();
}

hired_merchant::container::container(fb::game::server& server) :
    _server(server)
{ }

async::task<void> hired_merchant::container::refresh()
{
    auto world = fb::config<std::optional<uint32_t>>("world");
    if (!world)
        co_return;

    // Merchants hired or dismissed while the list is on its way are newer than the list.
    auto before  = std::vector<uint64_t>{};
    auto removed = this->_removed.load();
    this->_merchants.read([&before](const registry& merchants) {
        for (const auto& [id, merchant] : merchants)
        {
            before.push_back(id);
        }
    });

    auto resp = mp::response::GetMerchants{};
    try
    {
        resp = co_await this->_server.http.post("marketplace", "/marketplace/merchant/list", mp::request::GetMerchants{*world});
    }
    catch (const std::exception& e)
    {
        fb::logger::warn("hired merchants refresh failed: {}", e.what());
        co_return;
    }

    if (resp.error != 0)
    {
        fb::logger::warn("hired merchants refresh failed (error : {})", resp.error);
        co_return;
    }

    auto listed = std::unordered_set<uint64_t>{};
    for (const auto& merchant : resp.merchants)
    {
        listed.insert(merchant.id);
    }

    for (auto id : before)
    {
        if (listed.contains(id) == false)
            this->remove(id);
    }

    if (removed != this->_removed.load())
        co_return;

    for (const auto& merchant : resp.merchants)
    {
        this->spawn(merchant);
    }
}

void hired_merchant::container::spawn(const mp::Merchant& merchant)
{
    if (this->_server.maps.contains(merchant.map) == false)
        return;

    auto map = this->_server.maps[merchant.map];
    if (map == nullptr || map->active == false)
        return;

    auto thread = map->thread();
    if (thread == nullptr)
        return;

    auto created = false;
    auto npc     = std::shared_ptr<hired_merchant>{};
    this->_merchants.write([&](registry& merchants) {
        auto& entry = merchants[merchant.id];
        if (entry == nullptr)
        {
            auto npc_table = fb::model::table::npc;
            entry          = this->_server.make<hired_merchant>(npc_table[fb::model::const_value::hired_merchant::npc], merchant);
            created        = true;
        }

        npc = entry;
    });

    auto position  = fb::model::point16_t(merchant.x, merchant.y);
    auto direction = static_cast<DIRECTION>(merchant.direction);
    auto locked    = merchant.locked;
    auto builder   = thread->new_builder<void>();
    builder.func   = [this, npc, map, position, direction, locked, created](auto&) -> async::task<void> {
        if (created == false)
        {
            if (npc->map() != nullptr)
                npc->locked(locked);
        }
        else if (co_await npc->map(map, position))
        {
            npc->direction(direction);

            auto kept = this->_merchants.read([&npc](const registry& merchants) {
                return merchants.contains(npc->id);
            });
            if (kept == false)
                co_await npc->destroy();
        }
        else
        {
            // The next refresh tries again.
            fb::logger::warn("hired merchant {} could not enter map {}", npc->id, map->id);
            this->_merchants.write([&npc](registry& merchants) {
                merchants.erase(npc->id);
            });
        }
    };

    builder.enqueue();
}

void hired_merchant::container::remove(uint64_t id)
{
    this->_removed++;

    auto npc = std::shared_ptr<hired_merchant>{};
    this->_merchants.write([&npc, id](registry& merchants) {
        auto found = merchants.find(id);
        if (found == merchants.end())
            return;

        npc = std::move(found->second);
        merchants.erase(found);
    });

    if (npc == nullptr)
        return;

    auto map = npc->map();
    if (map == nullptr || map->thread() == nullptr)
        return;

    auto builder = map->thread()->new_builder<void>();
    builder.func = [npc](auto&) -> async::task<void> {
        co_await npc->destroy();
    };

    builder.enqueue();
}
