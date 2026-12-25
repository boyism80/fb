#ifndef __OBJECT_H__
#define __OBJECT_H__

#include <async/task.h>
#include <fb/actor/local.h>
#include <fb/game/spell.h>
#include <fb/lua.h>
#include <fb/model/model.h>
#include <fb/protocol/header.h>
#include <fb/stream.h>
#include <fb/thread_switchable.h>
#include <random.h>

#include <atomic>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <queue>
#include <shared_mutex>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace fb::game {

using namespace fb::model::enum_value;

enum class OBJECT_CURSOR : uint8_t
{
    ATTACK       = 0,
    INSPECT      = 11,
    INTERACT     = 12,
    INTERACT_ALT = 14,
    ITEM         = 15
};

using map_callback = std::function<async::task<bool>()>;

// Hooks run on the moving object's thread and must not wait for dialog input.
// before: the move is confirmed and the object has not left yet (also right before a server transfer).
//         Returning false cancels the move.
// after:  the object has just entered the map, in the same task. Not called on a server transfer.
struct map_options
{
    DESTROY_TYPE destroy_type       = DESTROY_TYPE::DEFAULT;
    bool         notify             = true;
    bool         skip_instance_rule = false;
    bool         ground_lifetime    = true;
    map_callback before             = {};
    map_callback after              = {};
};

struct effect_options
{
    uint16_t                            duration = 0;
    std::optional<fb::model::point16_t> position;
};

struct sound_options
{
    uint8_t                             volume = 100;
    std::optional<fb::model::point16_t> position;
    uint16_t                            interval = 0;
    std::optional<uint16_t>             percent;
    std::optional<uint16_t>             count;
    std::optional<uint16_t>             duration;
};

class server;
class map;
class character;
class buffs;
class objects;
class items;
class sector;
class appearance;

class object : public fb::thread_switchable
{
public:
    struct listener_t;
    struct initial_params;

    class container;

    LUA_PROTOTYPE

    using map_ptr        = std::shared_ptr<fb::game::map>;
    using object_ptr     = std::shared_ptr<object>;
    using appearance_ptr = std::shared_ptr<fb::game::appearance>;

    friend fb::game::buffs;
    friend fb::game::items;

private:
    fb::game::sector*         _sector = nullptr;
    mutable std::shared_mutex _map_lock;

protected:
    uint32_t                 _oid       = 0;
    uint32_t                 _model_id  = 0;
    OBJECT_TYPE              _what      = OBJECT_TYPE::UNKNOWN;
    fb::model::point16_t     _position  = fb::model::point16_t(0, 0);
    DIRECTION                _direction = DIRECTION::BOTTOM;
    map_ptr                  _map       = nullptr;
    std::atomic<fb::thread*> _thread    = nullptr; // read from IO threads for packet dispatch
    std::atomic<bool>        _moving    = false;

public:
    listener_t&       listener;
    fb::game::server& server;
    fb::game::buffs   buffs;

protected:
    object(fb::game::server& server, const fb::model::object& model, const initial_params& c);
    object(const object& right);

public:
    virtual ~object();

private:
    void              update_sector();
    async::task<bool> place(map_ptr map, std::optional<fb::model::point16_t> position, map_options options);
    async::task<void> invoke_map_character_hook(const fb::model::map& map_model, std::string_view hook);

    bool acts() const;

protected:
    virtual async::task<void> teardown(DESTROY_TYPE destroy_type);
    virtual void              on_direction_changed();
    virtual void              on_map_entered(fb::game::map& map);
    virtual void              on_map_left(fb::game::map& map);

public:
    virtual void on_init();

    [[nodiscard]] async::task<void>                         destroy(DESTROY_TYPE destroy_type = DESTROY_TYPE::DEFAULT);
    virtual size_t                                          send(const fb::stream& stream, bool encrypt = true, bool wrap = true);
    virtual size_t                                          send(const fb::protocol::header& response, bool encrypt = true, bool wrap = true);
    uint32_t                                                oid() const;
    void                                                    oid(uint32_t value);
    virtual const fb::model::object&                        model() const = 0;
    bool                                                    is(OBJECT_TYPE type) const;
    virtual std::string                                     name() const;
    virtual uint16_t                                        look() const;
    virtual uint8_t                                         color() const;
    virtual OBJECT_TYPE                                     what() const;
    virtual void                                            show();
    virtual void                                            show(object& you);
    virtual void                                            update_external();
    virtual void                                            update_external(object& you);
    virtual bool                                            super_hide() const;
    virtual bool                                            hidden() const;
    virtual bool                                            hidden(const object& target) const;
    virtual bool                                            hidden(ROLE role) const;
    bool                                                    visible(const object& viewer) const;
    virtual bool                                            blocks(const object& mover) const;
    virtual bool                                            blocks(ROLE role) const;
    virtual object_ptr                                      hit_target();
    virtual void                                            chat(std::string_view message, CHAT_TYPE chat_type = CHAT_TYPE::NORMAL, bool decorate = true);
    const fb::model::point16_t&                             position() const;
    virtual bool                                            position(uint16_t x, uint16_t y, bool refresh = false);
    virtual bool                                            position(const fb::model::point16_t position, bool refresh = false);
    [[nodiscard]] async::task<bool>                         move();
    [[nodiscard]] virtual async::task<bool>                 move(DIRECTION direction);
    uint16_t                                                x() const;
    bool                                                    x(uint16_t value);
    uint16_t                                                y() const;
    bool                                                    y(uint16_t value);
    DIRECTION                                               direction() const;
    bool                                                    direction(DIRECTION value);
    virtual async::task<bool>                               map(map_ptr map, std::optional<fb::model::point16_t> position = std::nullopt, map_options options = {});
    map_ptr                                                 map() const;
    async::task<std::optional<std::vector<fb::lua::value>>> script(std::string path, std::string func, std::vector<fb::lua::value> args);
    bool                                                    active_sector() const;
    bool                                                    sight(const fb::model::point16_t& position) const;
    bool                                                    sight(const fb::game::object& object) const;
    fb::model::area<uint16_t>                               sight_area() const;
    virtual fb::model::area<uint16_t>                       sight_area(const fb::model::point16_t& position) const;
    void                                                    show_sight_changes(const fb::model::area<uint16_t>& before, std::optional<fb::model::point16_t> near_before = std::nullopt);
    fb::model::point16_t                                    side_position(DIRECTION direction, int step = 1) const;
    fb::model::point16_t                                    front_position(int step = 1) const;
    object_ptr                                              side(DIRECTION direction, OBJECT_TYPE type = OBJECT_TYPE::OBJECT, int range = 1) const;
    std::vector<object_ptr>                                 sides(DIRECTION direction, OBJECT_TYPE type = OBJECT_TYPE::OBJECT) const;
    object_ptr                                              forward(OBJECT_TYPE type = OBJECT_TYPE::OBJECT, int range = 1) const;
    std::vector<object_ptr>                                 forwards(OBJECT_TYPE type = OBJECT_TYPE::OBJECT) const;
    double                                                  distance(const object& right) const;
    uint32_t                                                distance_sqrt(const object& right) const;
    virtual bool                                            condition(const std::vector<fb::model::dsl>& conditions) const;
    virtual bool                                            available() const;
    virtual void                                            hide(DESTROY_TYPE destroy_type = DESTROY_TYPE::DEFAULT);
    virtual void                                            hide(fb::game::object& to, DESTROY_TYPE destroy_type = DESTROY_TYPE::DEFAULT);
    std::vector<object_ptr>                                 sight_in(OBJECT_TYPE type = OBJECT_TYPE::OBJECT) const;
    std::vector<fb::actor::local<object>>                   nears(OBJECT_TYPE type = OBJECT_TYPE::OBJECT, bool contains_super_hide = false) const;
    void                                                    thread(fb::thread* value);
    virtual fb::thread*                                     thread() const override;
    virtual void                                            update_id();
    virtual void                                            update_map(const fb::game::map& map);
    virtual void                                            update_bgm(uint16_t bgm, uint8_t volume);
    virtual void                                            update_position();
    void                                                    sound(SOUND sound, const sound_options& options = {});
    void                                                    effect(uint16_t value, const effect_options& options = {});
    virtual appearance_ptr                                  appearance() const = 0;
    virtual bool                                            portrait() const   = 0;

    bool operator== (const object& right) const;
    bool operator!= (const object& right) const;
};

struct object::listener_t
{
    virtual void on_chat(fb::game::object& me, std::string_view message, CHAT_TYPE chat_type = CHAT_TYPE::NORMAL) = 0;
    virtual void on_direction(fb::game::object& me)                                                               = 0;
    virtual void on_show(fb::game::object& me)                                                                    = 0;
    virtual void on_show(fb::game::object& me, fb::game::object& you)                                             = 0;
    virtual void on_show(const std::vector<fb::game::object*>& objects, fb::game::object& you)                    = 0;
    virtual void on_update_external(fb::game::object& me)                                                         = 0;
    virtual void on_update_external(fb::game::object& me, fb::game::object& you)                                  = 0;
    virtual void on_hide(fb::game::object& me, DESTROY_TYPE destroy_type = DESTROY_TYPE::DEFAULT)                 = 0;
    virtual void on_hide(fb::game::object& me, fb::game::object& you, DESTROY_TYPE destroy_type)                  = 0;
    virtual void on_move(fb::game::object& me, const fb::model::point16_t& before)                                = 0;
    virtual void on_buff(fb::game::object& me, fb::game::buff& buff)                                              = 0;
    virtual void on_unbuff(fb::game::object& me, fb::game::buff& buff)                                            = 0;
    virtual void on_create(fb::game::object& me)                                                                  = 0;
    virtual void on_destroy(fb::game::object& me)                                                                 = 0;
    virtual void on_sound(fb::game::object& ch, SOUND sound, const sound_options& options)                        = 0;
    virtual void on_effect(fb::game::object& ch, uint16_t value, const effect_options& options)                   = 0;
    virtual void on_map_leave(fb::game::object& me, const fb::game::map& map)                                     = 0;
    virtual void on_map_enter(fb::game::object& me, const fb::game::map& map)                                     = 0;
};

struct object::initial_params
{
public:
    uint32_t                   id;
    const fb::model::point16_t position  = fb::model::point16_t();
    DIRECTION                  direction = DIRECTION::BOTTOM;
    map_ptr                    map       = nullptr;
};

class object::container
{
public:
    using ptrs                  = std::unordered_map<uint32_t, std::shared_ptr<object>>;
    using handle_predicate_type = std::function<bool(object&)>;

    class iterator
    {
    private:
        ptrs::const_iterator _it;

    public:
        explicit iterator(ptrs::const_iterator it);

        std::pair<uint32_t, fb::actor::local<object>> operator* () const;
        iterator&                                     operator++ ();
        bool                                          operator== (const iterator& other) const;
    };

private:
    ptrs                 _ptrs;
    uint32_t             _oid = 1;
    std::queue<uint32_t> _available_seq;

public:
    fb::game::map& owner;

    container(fb::game::map& map);
    ~container() = default;

private:
    uint32_t allocate_seq();

public:
    iterator                 begin() const;
    iterator                 end() const;
    uint32_t                 size() const;
    fb::actor::local<object> at(uint32_t i);
    void                     push(object& obj);
    object&                  pop(uint32_t fd);
    object&                  pop(object& obj);
    object*                  try_pop(uint32_t fd);
    object*                  try_pop(object& obj);

    void foreach(OBJECT_TYPE type, const handle_predicate_type& fn);
    bool contains(const std::shared_ptr<object>& obj) const;
    bool contains(uint32_t fd) const;

    fb::actor::local<object> operator[] (uint32_t fd);
};

} // namespace fb::game

#endif // !__OBJECT_H__
