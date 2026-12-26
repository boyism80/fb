#include <fb/game/character.h>

#include <fb/config.h>
#include <fb/game/map.h>
#include <fb/game/server.h>
#include <fb/logger.h>

#include <cstdint>
#include <optional>
#include <string>
#include <utility>

using namespace fb::game;

namespace internal_reqs = fb::protocol::internal::request;
namespace internal_resp = fb::protocol::internal::response;

character::follow::follow(character& owner) :
    _owner(owner)
{ }

async::task<std::optional<internal_resp::Locate>> character::follow::locate(std::string name)
{
    if (fb::config<std::optional<uint32_t>>("world").has_value() == false)
        co_return std::nullopt;

    try
    {
        auto&& resp = co_await this->_owner.server.http.post("internal", "/in-game/locate", internal_reqs::Locate{this->_owner.world(), this->_owner.name(), name});
        if (resp.error != static_cast<uint32_t>(ERROR_CODE::NONE) || resp.id == fb::config<uint8_t>("id"))
            co_return std::nullopt;

        co_return resp;
    }
    catch (std::exception& e)
    {
        fb::logger::warn("{} could not locate {}: {}", this->_owner.name(), name, e.what());
        co_return std::nullopt;
    }
}

async::task<bool> character::follow::start(FOLLOW_TYPE type, std::string name)
{
    auto target = co_await this->locate(name);
    if (target.has_value() == false)
        co_return false;

    co_return co_await this->start(type, std::move(name), target->ip, target->port, target->id);
}

async::task<bool> character::follow::start(FOLLOW_TYPE type, std::string name, std::string ip, uint16_t port, uint8_t host)
{
    auto home     = this->_owner.map();
    auto position = this->_owner.position();
    if (home != nullptr && home->model().return_to.has_value())
    {
        home = this->_owner.server.maps.find(home->model().return_to.value());
        if (home != nullptr)
            position = home->model().spawn_position().value_or(fb::model::point16_t{0, 0});
    }

    if (home == nullptr)
        co_return false;

    auto option = transfer_option{
        .follow = transfer_follow{.type = type, .name = std::move(name)}
    };
    co_return co_await this->_owner.transfer(*home, position, std::move(ip), port, host, option) == transfer_result::STARTED;
}

async::task<bool> character::follow::summon(std::string name)
{
    auto map = this->_owner.map();
    if (map == nullptr || fb::config<std::optional<uint32_t>>("world").has_value() == false)
        co_return false;

    try
    {
        auto&& resp = co_await this->_owner.server.http.post("internal", "/in-game/summon", internal_reqs::Summon{this->_owner.world(), this->_owner.name(), name, map->model().id});
        co_return resp.error == static_cast<uint32_t>(ERROR_CODE::NONE);
    }
    catch (std::exception& e)
    {
        fb::logger::warn("{} could not summon {}: {}", this->_owner.name(), name, e.what());
        co_return false;
    }
}
