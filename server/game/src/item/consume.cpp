#include <fb/encoding.h>
#include <fb/game/character.h>
#include <fb/game/item.h>
#include <fb/game/server.h>

#include <json/json.h>

#include <tuple>

using namespace fb::game;

consume::consume(fb::game::server& server, const fb::model::consume& model, const initial_params& params) :
    fb::game::item(server, model, params)
{ }

consume::consume(const consume& right) :
    fb::game::item(right)
{ }

consume::~consume()
{ }

const fb::model::consume& consume::model() const
{
    return static_cast<const fb::model::consume&>(fb::model::table::item[this->_model_id]);
}

async::task<bool> consume::active()
{
    if (this->_container == nullptr)
        co_return false;

    auto owner = this->_container->owner();
    if (owner == nullptr)
        co_return false;

    if (this->_count == 0)
        co_return false;

    owner->stat.use(this->model());

    std::ignore = co_await fb::game::item::active();
    this->_count--;

    owner->action(ACTION::EAT, DURATION::EAT);
    owner->sound(SOUND::EAT);
    owner->listener.on_item_update(*owner, owner->items.index(this->shared_from_this_as<fb::game::item>()));

    // Log item consume event
    auto log_data               = Json::Value();
    log_data["character_id"]    = static_cast<Json::Int64>(owner->id);
    log_data["character_name"]  = UTF8(owner->name(), PLATFORM::WINDOWS);
    log_data["item_id"]         = static_cast<Json::Int64>(this->model().id);
    log_data["item_name"]       = UTF8(this->name(), PLATFORM::WINDOWS);
    log_data["remaining_count"] = static_cast<Json::Int64>(this->_count);
    if (this->_uid != 0)
        log_data["item_uid"] = static_cast<Json::UInt64>(this->_uid);

    owner->server.log.write("item_consume", log_data);

    if (this->empty())
        std::ignore = owner->items.remove(this->shared_from_this_as<fb::game::item>(), -1, ITEM_DELETE_TYPE::EAT);

    co_return true;
}