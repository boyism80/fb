#include <fb/amqp_route.h>
#include <fb/encoding.h>
#include <fb/game/handler.h>
#include <fb/game/server.h>
#include <fb/log_collector.h>

#include <json/json.h>

#include <chrono>
#include <cstddef>
#include <cstdint>
#include <exception>
#include <stdexcept>
#include <string_view>
#include <tuple>

using namespace fb::game;
using namespace fb::model::enum_value;
using namespace std::chrono_literals;

namespace game_reqs     = fb::protocol::game::request;
namespace internal      = fb::protocol::internal;
namespace internal_reqs = fb::protocol::internal::request;

bool fb::game::server::assert_tps(const fb::socket<fb::game::character>& socket) const
{
    // Called from the IO thread while a logic thread may release the session.
    auto ch = socket.data_ptr();
    if (ch == nullptr)
        return true;

    return ch->role() == ROLE::USER;
}

bool fb::game::server::accepts(const fb::socket<fb::game::character>& socket, bool spectator) const
{
    auto ch = socket.data_ptr();
    if (ch == nullptr)
        return true;

    if (spectator == false && ch->watching.lock() != nullptr)
        return false;

    return ch->transferring() == false && ch->transferred() == false;
}

bool fb::game::server::homing() const
{
    return true;
}

async::task<bool> fb::game::server::on_connected(fb::socket<character>& socket)
{
    co_return true;
}

async::task<void> fb::game::server::unload(character& ch)
{
    this->matches.leave(ch);

    ch.group.detach();

    auto& clan_id = ch.clan.id();
    if (clan_id.has_value())
    {
        try
        {
            auto address = character::container::address(ch.shared_from_this_as<character>());
            this->clans.write(clan_id.value(), [&ch, &address](auto& clan) {
                clan->detach(ch.id, address);
            });
        }
        catch (const std::runtime_error&)
        { }
        ch.clan.reset();
    }

    // remove() erases by id and name; a failed duplicate insert must not evict the character already online.
    this->characters.remove(ch.shared_from_this_as<character>());

    co_await ch.destroy();
}

async::task<bool> fb::game::server::on_disconnected(fb::socket<character>& socket)
{
    {
        auto session = socket.data_ptr();
        if (session == nullptr)
            co_return false;

        // A character still loading is cleaned up and logged out by the login handler.
        if (session->abort_login())
            co_return false;
    }

    auto world       = uint32_t{0};
    auto name        = std::string();
    auto transferred = false;
    auto saved       = false;
    std::ignore      = co_await this->actors.stop(socket.actor(), [&](character& ch) -> async::task<void> {
        if (ch.trade != nullptr)
            std::ignore = ch.trade->cancel(ch);

        if (ch.spectate != nullptr)
            co_await ch.spectate->clear();

        if (auto watching = ch.watching.lock(); watching != nullptr)
            co_await watching->leave(character::container::address(ch.shared_from_this_as<character>()));

        // A script waiting on a dialog keeps the character alive, so it must not outlive the session.
        ch.dialog.cancel("disconnected");

        fb::logger::info("{} has disconnected.", ch.name());

        world       = ch.world();
        name        = ch.name();
        transferred = ch.transferred();
        try
        {
            if (this->running())
                std::ignore = co_await this->save(ch);

            saved = true;
        }
        catch (std::exception& e)
        {
            fb::logger::fatal(e.what());
        }

        co_await ch.matchmaker.drop_ticket();

        // Log logout event
        auto log_data              = Json::Value();
        log_data["character_id"]   = static_cast<Json::Int64>(ch.id);
        log_data["character_name"] = ch.name();
        log_data["level"]          = ch.level();
        auto map                   = ch.map();
        if (map != nullptr)
        {
            log_data["map"]        = map->model().id;
            log_data["position_x"] = ch.position().x;
            log_data["position_y"] = ch.position().y;
        }

        this->log.write("logout", log_data);

        co_await this->unload(ch);
        socket.data(nullptr);
    });

    socket.data(nullptr);
    if (saved && transferred == false)
    {
        try
        {
            auto resp = co_await this->http.post("internal", "/in-game/logout", internal_reqs::Logout{world, name, fb::config<uint8_t>("id")});
            if (resp.success == false)
                fb::logger::fatal("Character {} logout failed: {}", name, resp.reason.value_or(""));
        }
        catch (std::exception& e)
        {
            fb::logger::fatal(e.what());
        }
    }

    co_return true;
}

async::task<void> fb::game::server::on_exit()
{
    while (true)
    {
        auto pending = size_t{0};
        for (uint8_t i = 0; i < this->threads.count(); ++i)
        {
            auto thread = this->threads.at(i);
            if (thread != nullptr)
                pending += thread->queue_size();
        }

        if (pending == 0)
            break;

        co_await this->sleep(10ms);
    }

    co_await this->save();
    co_await this->maps.cleanup();
    co_return;
}

void fb::game::server::on_init_amqp(fb::amqp::socket& amqp)
{
    auto scope = fb::amqp_scope();
    auto id    = fb::config<uint32_t>("id");
    this->handler.amqp.declare_queue("amq.direct", "fb.global");
    for (auto& t : fb::k_amqp_topics)
    {
        if (std::string_view(t.name) == "castle" && scope == "cross")
            continue;

        this->handler.amqp.declare_queue("amq.direct", fb::amqp_key(t.name, scope, id));
    }
}
