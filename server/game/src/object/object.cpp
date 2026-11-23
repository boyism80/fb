#include <fb/game/object.h>

#include <fb/config.h>
#include <fb/game/character.h>
#include <fb/game/map.h>
#include <fb/game/server.h>
#include <fb/model/model.h>

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <exception>
#include <filesystem>
#include <format>
#include <iterator>
#include <memory>
#include <mutex>
#include <optional>
#include <shared_mutex>
#include <stdexcept>
#include <string>
#include <string_view>
#include <thread>
#include <tuple>
#include <unordered_set>
#include <utility>
#include <vector>

using namespace fb::game;

object::object(fb::game::server& server, const fb::model::object& model, const initial_params& params) :
    fb::thread_switchable(params.id),
    server(server),
    listener(server.listener),
    _oid(params.id),
    _model_id(model.id),
    _what(model.what()),
    _position(params.position),
    _direction(params.direction),
    _map(params.map),
    buffs(*this)
{
    this->listener.on_create(*this);
}

object::object(const object& right) :
    object(
        right.server,
        right.model(),
        initial_params{.id = right._oid, .position = right._position, .direction = right._direction, .map = right._map})
{ }

object::~object()
{
    this->listener.on_destroy(*this);
}

void object::on_direction_changed()
{ }

void object::on_map_entered(fb::game::map& map)
{ }

void object::on_map_left(fb::game::map& map)
{ }

bool object::is(OBJECT_TYPE type) const
{
    auto mine = this->what();
    return ENUM_IN(mine, type);
}

const std::string& object::name() const
{
    return this->model().name;
}

uint16_t object::look() const
{
    return this->model().look;
}

uint8_t object::color() const
{
    return this->model().color;
}

OBJECT_TYPE object::what() const
{
    return this->_what;
}

void object::show()
{
    this->assert_thread();
    this->listener.on_show(*this);
}

void object::show(object& to)
{
    this->assert_thread();
    if (this->visible(to) == false)
        return;

    this->listener.on_show(*this, to);
}

bool object::visible(const object& viewer) const
{
    return viewer.sight(*this) && this->hidden(viewer) == false;
}

void object::update_external()
{
    this->assert_thread();
    this->listener.on_update_external(*this);
}

void object::update_external(object& to)
{
    this->assert_thread();
    this->listener.on_update_external(*this, to);
}

bool object::super_hide() const
{
    return false;
}

bool object::hidden() const
{
    return false;
}

bool object::hidden(const object& target) const
{
    return false;
}

bool object::hidden(ROLE role) const
{
    return this->hidden();
}

void object::on_init()
{ }

async::task<void> object::destroy(DESTROY_TYPE destroy_type)
{
    this->assert_thread();

    co_await this->server.destroy(*this, destroy_type);
}

size_t object::send(const fb::stream& stream, bool encrypt, bool wrap)
{
    this->assert_thread();
    return 0;
}

size_t object::send(const fb::protocol::header& response, bool encrypt, bool wrap)
{
    this->assert_thread();
    return 0;
}

uint32_t object::oid() const
{
    this->assert_thread();

    if (this->_map == nullptr)
        return 0xFFFFFFFD;

    return this->_oid;
}

void object::oid(uint32_t value)
{
    this->assert_thread();

    this->_oid = value;
    this->update_id();
}

void object::chat(std::string_view message, CHAT_TYPE chat_type, bool decorate)
{
    this->assert_thread();

    if (decorate)
    {
        auto decorated = std::string{};
        switch (chat_type)
        {
        case CHAT_TYPE::SHOUT:
            decorated = std::format("{}! {}", this->name(), message);
            break;

        default:
            decorated = std::format("{}: {}", this->name(), message);
            break;
        }

        this->listener.on_chat(*this, decorated, chat_type);
    }
    else
    {
        this->listener.on_chat(*this, message, chat_type);
    }
}

const fb::model::point16_t& object::position() const
{
    this->assert_thread();

    return this->_position;
}

bool object::position(uint16_t x, uint16_t y, bool refresh)
{
    this->assert_thread();

    if (this->_map == nullptr)
        return false;

    if (this->_position.x == x && this->_position.y == y)
        return true;

    auto before       = this->_position;
    auto before_sight = this->sight_area();
    this->_position.x = std::max(0, std::min(this->_map->width() - 1, int32_t(x)));
    this->_position.y = std::max(0, std::min(this->_map->height() - 1, int32_t(y)));

    if (refresh)
        this->update_position();

    if (before_sight.contains(this->_position) == false)
        this->show(*this);

    this->update_sector();

    for (auto& obj : this->_map->nears(before))
    {
        if (this == obj.get())
            continue;

        // I left the other object's sight
        if (obj->sight(before) && !obj->sight(*this))
        {
            this->hide(*obj);
        }
    }

    for (auto& obj : this->_map->nears(this->_position))
    {
        if (this == obj.get())
            continue;

        auto seen_before = obj->sight(before);
        auto seen_after  = obj->sight(*this);

        if (!seen_before && seen_after) // I entered the other object's sight
        {
            this->show(*obj);
        }
        else if (refresh && seen_before && seen_after) // Force refresh while already in sight
        {
            this->show(*obj);
        }
    }

    this->show_sight_changes(before_sight, before);

    return true;
}

void object::show_sight_changes(const fb::model::area<uint16_t>&    before,
                                std::optional<fb::model::point16_t> near_before)
{
    this->assert_thread();

    if (this->_map == nullptr)
        return;

    auto seen = std::unordered_set<fb::game::object*>{};
    auto scan = [&](const fb::model::point16_t& at) {
        for (auto& obj : this->_map->nears(at))
        {
            if (this == obj.get() || seen.insert(obj.get()).second == false)
                continue;

            auto was = before.contains(obj->_position);
            auto now = this->sight(*obj);
            if (was && !now)
                obj->hide(*this);
            else if (!was && now)
                obj->show(*this);
        }
    };

    scan(this->_position);
    if (near_before.has_value())
        scan(near_before.value());
}

bool object::position(const fb::model::point16_t position, bool refresh)
{
    this->assert_thread();

    return this->position(position.x, position.y, refresh);
}

async::task<bool> object::move()
{
    this->assert_thread();

    co_return co_await this->move(this->_direction);
}

async::task<bool> object::move(DIRECTION direction)
{
    this->assert_thread();

    if (this->_map == nullptr)
        co_return false;

    auto after = this->side_position(direction);
    if (this->_map->movable(*this, this->_position, direction) == false)
        co_return false;

    if (this->direction(direction) == false)
        co_return false;

    auto before = this->_position;
    this->position(after);

    this->listener.on_move(*this, before);

    co_return true;
}

uint16_t object::x() const
{
    this->assert_thread();

    return this->_position.x;
}

bool object::x(uint16_t value)
{
    this->assert_thread();

    return this->position(value, this->_position.y);
}

uint16_t object::y() const
{
    this->assert_thread();

    return this->_position.y;
}

bool object::y(uint16_t value)
{
    this->assert_thread();

    return this->position(this->_position.x, value);
}

DIRECTION object::direction() const
{
    this->assert_thread();

    return this->_direction;
}

bool object::direction(DIRECTION value)
{
    this->assert_thread();

    if (value != DIRECTION::LEFT && value != DIRECTION::TOP && value != DIRECTION::RIGHT && value != DIRECTION::BOTTOM)
        return false;

    this->_direction = value;
    this->on_direction_changed();
    this->listener.on_direction(*this);

    return true;
}

std::shared_ptr<fb::game::map> object::map() const
{
    this->assert_thread();
    auto _ = std::shared_lock(this->_map_lock);
    return this->_map;
}

async::task<void> object::invoke_map_character_hook(const fb::model::map& map_model, std::string_view hook)
{
    if (this->is(OBJECT_TYPE::CHARACTER) == false)
        co_return;

    auto path = std::format("scripts/map/{}.lua", map_model.id);
    auto func = std::string(hook);

    auto lua = this->server.lua.open(path, func);
    if (!lua)
        co_return;

    lua->pushobject(*this);
    std::ignore = co_await fb::lua::call(std::move(lua), this->weak_from_this_as<object>(), 1);
}

async::task<std::optional<std::vector<fb::lua::value>>> object::script(std::string                 path,
                                                                       std::string                 func,
                                                                       std::vector<fb::lua::value> args)
{
    this->assert_thread();

    if (path.starts_with("scripts/") == false)
        path = std::format("scripts/{}", path);

    path = std::filesystem::path(path).lexically_normal().generic_string();
    if (path.starts_with("scripts/test/") && fb::config<bool>("integration_test", false) == false)
    {
        fb::logger::warn("script: {} is only allowed on integration test servers", path);
        co_return std::nullopt;
    }

    // No parent: completion must stay on the thread that resumes the child, not hop to the caller.
    auto lua = this->server.lua.open(path, func);
    if (!lua)
        co_return std::nullopt;

    lua->pushobject(*this);
    for (const auto& arg : args)
    {
        arg.push(*lua);
    }

    co_return co_await fb::lua::call(std::move(lua),
                                     this->weak_from_this_as<object>(),
                                     static_cast<int>(args.size()) + 1);
}

void object::update_sector()
{
    this->assert_thread();

    auto before = this->_sector;
    auto after  = this->_map != nullptr ? this->_map->sectors.at(this->_position) : nullptr;
    if (before == after)
        return;

    if (before)
        before->erase(this->shared_from_this_as<object>());

    this->_sector = after;
    if (after)
        after->push(this->shared_from_this_as<object>());
}

bool object::active_sector() const
{
    this->assert_thread();
    return this->_sector != nullptr && this->_map->sectors.activated(*this->_sector);
}

bool object::sight(const fb::model::point16_t& position) const
{
    this->assert_thread();

    return this->sight_area(this->_position).contains(position);
}

bool object::sight(const object& object) const
{
    this->assert_thread();

    if (this->_map == nullptr)
        return false;

    if (this->_map != object.map())
        return false;

    return this->sight(object._position);
}

fb::model::area<uint16_t> object::sight_area(const fb::model::point16_t& position) const
{
    auto& map = this->_map;
    if (map == nullptr)
        return fb::model::area<uint16_t>(0, 0, 0, 0);

    fb::model::point16_t begin, end;

    if (position.x <= map::HALF_SCREEN_WIDTH)
    {
        begin.x = 0;
        end.x   = map::MAX_SCREEN_WIDTH;
    }
    else if (position.x >= map->width() - map::HALF_SCREEN_WIDTH)
    {
        begin.x = std::max(int32_t(0), int32_t(map->width() - map::MAX_SCREEN_WIDTH - 1));
        end.x   = std::max(int32_t(0), int32_t(map->width() - 1));
    }
    else
    {
        begin.x = std::max(int32_t(0), int32_t(position.x - map::HALF_SCREEN_WIDTH - 1));
        end.x   = std::max(int32_t(0), int32_t(position.x + map::HALF_SCREEN_WIDTH + 1));
    }

    if (position.y <= map::HALF_SCREEN_HEIGHT)
    {
        begin.y = 0;
        end.y   = map::MAX_SCREEN_HEIGHT;
    }
    else if (position.y >= map->height() - map::HALF_SCREEN_HEIGHT)
    {
        begin.y = std::max(int32_t(0), int32_t(map->height() - map::MAX_SCREEN_HEIGHT - 1));
        end.y   = std::max(int32_t(0), map->height() - 1);
    }
    else
    {
        begin.y = std::max(int32_t(0), int32_t(position.y - map::HALF_SCREEN_HEIGHT - 1));
        end.y   = std::max(int32_t(0), int32_t(position.y + map::HALF_SCREEN_HEIGHT + 1));
    }

    return fb::model::area<uint16_t>(static_cast<uint16_t>(begin.x),
                                     static_cast<uint16_t>(begin.y),
                                     static_cast<uint16_t>(end.x) + 1,
                                     static_cast<uint16_t>(end.y) + 1);
}

fb::model::area<uint16_t> object::sight_area() const
{
    this->assert_thread();
    return this->sight_area(this->_position);
}

async::task<bool> object::map(map_ptr map, std::optional<fb::model::point16_t> position, map_options options)
{
    if (this->_map == nullptr && map != nullptr)
    {
#if defined DEBUG || defined _DEBUG
        auto* map_thread = map->thread();
        if (map_thread == nullptr)
            throw std::runtime_error("active thread is null");

        if (std::this_thread::get_id() != map_thread->id())
            throw std::runtime_error("active thread not matched");
#endif
    }
    else
    {
        this->assert_thread();
    }

    if (map != nullptr && position.has_value() == false)
        position = map->model().spawn_position();

    if (map != nullptr && this->_moving.exchange(true))
        co_return false;

    auto from   = this->_map;
    auto placed = co_await this->place(map, position, options);
    if (map != nullptr)
        this->_moving = false;

    if (placed == false || map == nullptr)
        co_return placed;

    try
    {
        if (this->_map != from)
        {
            co_await this->invoke_map_character_hook(this->_map->model(), "on_map_enter");

            // on_map_enter may call me:map() (e.g. castle evict), which switches this
            // coroutine onto the destination thread. Re-anchor to the object's current
            // thread before returning so the caller's assert_thread / name() stay valid.
            co_await this->server.threads.switching(this->weak_from_this_as<object>());
        }

        if (options.after)
        {
            try
            {
                std::ignore = co_await options.after();
            }
            catch (std::exception& e)
            {
                fb::logger::warn("map after hook error: {}", e.what());
            }
        }
    }
    catch (...)
    {
        co_return false;
    }

    co_return true;
}

async::task<bool> object::place(map_ptr map, std::optional<fb::model::point16_t> position, map_options options)
{
    auto weak         = this->weak_from_this_as<object>();
    auto requested    = position.value_or(fb::model::point16_t{0, 0});
    auto destroy_type = options.destroy_type;
    auto notify       = options.notify;
    try
    {
        if (this->_map == map)
        {
            if (options.before && co_await options.before() == false)
                co_return false;

            this->position(requested, true);
            co_return true;
        }

        // if destination is null, erase cache of map
        // and broadcast all near characters
        // and set default map(id = 0) and position(1, 1)
        if (map == nullptr)
        {
            if (this->_map != nullptr)
                co_await this->invoke_map_character_hook(this->_map->model(), "on_map_leave");

            // broadcast near characters
            for (const auto& x : this->_map->nears(this->_position))
            {
                if (x.get() != this)
                    this->hide(*x, destroy_type);
            }

            // erase cache of map
            this->_map->objects.pop(*this);

            // don't call 'update_sector'
            // when object's map has changed, active thread is changed too.
            if (this->_sector != nullptr)
            {
                this->_sector->erase(this->shared_from_this_as<object>());
                this->_sector = nullptr;
            }

            // Call listener for packet response
            this->listener.on_map_leave(*this, *this->_map);
            this->on_map_left(*this->_map);

            {
                auto _     = std::unique_lock(this->_map_lock);
                this->_map = nullptr;
            }

            co_await this->server.threads.switching(weak);
            this->_position = fb::model::point16_t(1, 1);
            co_return true;
        }

        if (map->active == false)
            co_return false;

        if (map->closing())
            co_return false;

        if (this->server.maps.load_tiles(map) == false)
            co_return false;

        if (options.before && co_await options.before() == false)
            co_return false;

        // here the character is on some map.
        // set map to null.
        auto before_position = fb::model::point16_t{requested};
        before_position.x    = std::min<uint16_t>(requested.x, map->width() - 1);
        before_position.y    = std::min<uint16_t>(requested.y, map->height() - 1);

        if (this->_map != nullptr)
        {
            if (this->_map->model().id == map->model().id)
            {
                for (const auto& x : this->_map->nears(this->_position))
                {
                    if (x.get() != this)
                        x->hide(*this);
                }
            }

            map_options leave_options;
            leave_options.destroy_type = destroy_type;
            std::ignore                = co_await this->map(nullptr, std::nullopt, leave_options);
        }

        {
            auto _ = std::unique_lock(this->_map_lock);

            this->_map    = map;
            this->_thread = map->thread();
        }

        co_await this->server.actors.migrate(this->shared_from_this_as<object>(), *this->thread());
        if (this->_map != map)
            co_return false;

        // The instance may have started closing while this object was leaving its previous map.
        // Checking again on the map thread is enough: nothing below suspends before objects.push,
        // so a destroy that starts later still sees this object in its snapshot.
        if (map->closing())
        {
            auto source = map->source();
            if (source == nullptr)
            {
                auto _     = std::unique_lock(this->_map_lock);
                this->_map = nullptr;
                co_return false;
            }

            {
                auto _ = std::unique_lock(this->_map_lock);

                this->_map    = source;
                this->_thread = source->thread();
            }

            map = source;
            co_await this->server.actors.migrate(this->shared_from_this_as<object>(), *this->thread());
            if (this->_map != map)
                co_return false;
        }

        // Call listener for packet response
        this->listener.on_map_enter(*this, *map);

        this->_position = before_position;

        this->update_sector();

        // insert character into map cache
        this->_map->objects.push(*this);
        this->on_map_entered(*map);
        this->update_map(*map);
        this->update_position();
        if (notify)
            this->show();

        this->update_bgm(map->model().bgm, 100);

        if (notify)
        {
            auto nears = map->nears(this->_position);
            auto shown = std::vector<object*>();
            for (auto& obj : nears)
            {
                if (obj.get() != this && obj->visible(*this))
                    shown.push_back(obj.get());
            }

            this->listener.on_show(shown, *this);
        }

        co_return true;
    }
    catch (std::exception& e)
    {
        co_return false;
    }
    catch (...)
    {
        co_return false;
    }
}

fb::model::point16_t object::side_position(DIRECTION direction, int step) const
{
    auto front = this->position();
    switch (direction)
    {
    case DIRECTION::TOP:
        front.y -= step;
        break;

    case DIRECTION::BOTTOM:
        front.y += step;
        break;

    case DIRECTION::LEFT:
        front.x -= step;
        break;

    case DIRECTION::RIGHT:
        front.x += step;
        break;
    }

    return front;
}

fb::model::point16_t object::front_position(int step) const
{
    return this->side_position(this->_direction, step);
}

std::shared_ptr<fb::game::object> object::side(DIRECTION direction, OBJECT_TYPE type, int range) const
{
    this->assert_thread();

    auto map = this->_map;
    if (map == nullptr)
        return nullptr;

    auto result = std::shared_ptr<fb::game::object>(nullptr);
    for (auto step = 1; step <= range && result == nullptr; step++)
    {
        auto front = this->side_position(direction, step);
        if (map->in_ground(front) == false)
            break;

        auto nears = map->nears(front, type);
        auto found = std::find_if(nears.begin(), nears.end(), [this, &front](auto x) {
            if (x->hidden(*this))
                return false;

            return x->position() == front;
        });

        if (found != nears.end())
            result = *found;
    }

    return result;
}

std::vector<std::shared_ptr<fb::game::object>> object::sides(DIRECTION direction, OBJECT_TYPE type) const
{
    this->assert_thread();

    auto result = std::vector<std::shared_ptr<fb::game::object>>();
    try
    {
        auto map = this->_map;
        if (map == nullptr)
            throw std::exception();

        auto front = this->position();
        switch (direction)
        {
        case DIRECTION::TOP:
            front.y--;
            break;

        case DIRECTION::BOTTOM:
            front.y++;
            break;

        case DIRECTION::LEFT:
            front.x--;
            break;

        case DIRECTION::RIGHT:
            front.x++;
            break;
        }

        if (map->in_ground(front) == false)
            throw std::exception();

        auto nears = map->nears(this->_position, type);
        std::copy_if(nears.begin(), nears.end(), std::back_inserter(result), [this, &front](auto x) {
            if (x->hidden(*this))
                return false;

            return x->position() == front;
        });
    }
    catch (std::exception&)
    { }

    return std::move(result);
}

std::shared_ptr<fb::game::object> object::forward(OBJECT_TYPE type, int range) const
{
    this->assert_thread();

    return this->side(this->_direction, type, range);
}

std::vector<std::shared_ptr<fb::game::object>> object::forwards(OBJECT_TYPE type) const
{
    this->assert_thread();

    return this->sides(this->_direction, type);
}

std::vector<std::shared_ptr<fb::game::object>> object::sight_in(OBJECT_TYPE type) const
{
    this->assert_thread();
    auto result = std::vector<std::shared_ptr<fb::game::object>>{};
    for (auto& obj : this->nears())
    {
        if (obj->is(type) == false)
            continue;

        if (obj->hidden(*this))
            continue;

        if (this->sight(*obj) == false)
            continue;

        result.push_back(std::static_pointer_cast<fb::game::object>(obj));
    }

    return std::move(result);
}

std::vector<std::shared_ptr<fb::game::object>> object::nears(OBJECT_TYPE type, bool contains_super_hide) const
{
    this->assert_thread();
    if (this->_map == nullptr)
        return {};

    auto result = std::vector<std::shared_ptr<fb::game::object>>{};
    for (const auto& obj : this->_map->nears(this->_position))
    {
        if (this == obj.get())
            continue;

        if (!contains_super_hide && obj->hidden(*this))
            continue;

        if (obj->is(type) == false)
            continue;

        result.push_back(std::static_pointer_cast<fb::game::object>(obj));
    }

    return std::move(result);
}

double object::distance(const object& right) const
{
    this->assert_thread();

    return std::sqrt(this->distance_sqrt(right));
}

uint32_t object::distance_sqrt(const object& right) const
{
    this->assert_thread();

    return (uint32_t)std::pow(this->_position.x - right._position.x, 2) +
           (uint32_t)std::pow(this->_position.y - right._position.y, 2);
}

bool object::condition(const std::vector<fb::model::dsl>& conditions) const
{
    this->assert_thread();

    return true;
}

bool object::available() const
{
    this->assert_thread();

    return true;
}

void object::hide(DESTROY_TYPE destroy_type)
{
    this->listener.on_hide(*this, destroy_type);
}

void object::hide(object& to, DESTROY_TYPE destroy_type)
{
    this->listener.on_hide(*this, to, destroy_type);
}

void object::thread(fb::thread* value)
{
    this->assert_thread();
    auto _ = std::unique_lock(this->_map_lock);

    this->_thread = value;
}

fb::thread* object::thread() const
{
    auto _ = std::shared_lock(this->_map_lock);

    auto thread = this->_thread.load();
    if (thread != nullptr)
        return thread;
    else
        return this->server.threads.modular(this->_model_id);
}

void object::update_id()
{ }

void object::update_map(const fb::game::map& map)
{ }

void object::update_bgm(uint16_t bgm, uint8_t volume)
{ }

void object::update_position()
{ }

void object::sound(SOUND sound, uint8_t volume)
{
    this->listener.on_sound(*this, sound, volume);
}

void object::effect(uint8_t value)
{
    this->listener.on_effect(*this, value);
}

bool object::operator== (const object& right) const
{
    this->assert_thread();

    return this->_map == right._map && this->oid() == right.oid();
}

bool object::operator!= (const object& right) const
{
    this->assert_thread();

    return !((*this) == right);
}
