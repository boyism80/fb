#ifndef __MOB_H__
#define __MOB_H__

#include <async/task.h>
#include <fb/actor/ref.h>
#include <fb/game/appearance.h>
#include <fb/game/item.h>
#include <fb/game/life.h>

#include <chrono>
#include <cstdint>
#include <memory>
#include <optional>
#include <string>
#include <string_view>
#include <thread>
#include <vector>

namespace fb::game {

using namespace std::chrono_literals;

class character;
class ai;

class map;

enum class MOB_PARTS_MODE : uint8_t
{
    PARTS = 0, // Part has its own HP; body HP is the sum of parts
    BODY  = 1, // Part is hitbox only; clients never see it and only body HP decreases
};

class rezen : public std::enable_shared_from_this<rezen>
{
public:
    using table_ptr = std::shared_ptr<fb::model::___mob_spawn>;

private:
    fb::game::server&                  _server;
    std::weak_ptr<fb::game::map>       _map;
    table_ptr                          _table; // generation the index belongs to; a reload does not shift it
    uint32_t                           _parent = 0;
    uint32_t                           _index  = 0;
    uint16_t                           _count  = 0;
    std::optional<fb::model::datetime> _respawn_time;

public:
    rezen(fb::game::server& server, const table_ptr& table, uint32_t parent, uint32_t index, const std::shared_ptr<fb::game::map>& map);
    ~rezen() = default;

    const fb::model::mob_spawn&     model() const;
    const table_ptr&                table() const;
    void                            table(const table_ptr& value);
    uint32_t                        map_id() const;
    fb::model::timespan             interval() const;
    void                            decrease();
    void                            shift(const fb::model::timespan& delta);
    [[nodiscard]] async::task<void> spawn(std::thread::id thread_id);
    void                            force_spawn(std::thread::id thread_id);
    [[nodiscard]] async::task<void> despawn_all();
};

class mob : public life
{
public:
    enum class spawn_type : uint8_t
    {
        NATURAL,
        SUMMONED,
        CLONE
    };

    using model_type     = fb::model::mob;
    using item_vector_t  = std::vector<std::shared_ptr<fb::game::item>>;
    using appearance_ptr = std::shared_ptr<fb::game::appearance>;
    using parts_vector_t = std::vector<std::shared_ptr<mob>>;

    LUA_PROTOTYPE

    struct listener_t;

    struct initial_params : fb::game::life::initial_params
    {
    public:
        const bool                     alive = false;
        std::weak_ptr<fb::game::rezen> rezen;
        character*                     owner = nullptr;
        spawn_type                     spawn = spawn_type::NATURAL;
    };

private:
    fb::model::datetime                   _action_time;
    fb::actor::ref<life>                  _target;
    fb::actor::ref<life>                  _oblivion;
    std::weak_ptr<rezen>                  _rezen;
    bool                                  _action_busy = false;
    item_vector_t                         _items;
    bool                                  _hidden = false;
    std::unique_ptr<ai>                   _ai_strategy;
    std::weak_ptr<mob>                    _body;
    std::vector<std::weak_ptr<mob>>       _parts;
    MOB_PARTS_MODE                        _parts_mode = MOB_PARTS_MODE::PARTS;
    const spawn_type                      _spawn_type;
    std::optional<character_appearance<>> _mimicry;
    std::string                           _custom_name;
    std::optional<uint64_t>               _override_hp;
    std::optional<uint64_t>               _override_mp;

public:
    const fb::actor::ref<character> owner;
    mob::listener_t&                listener;
    fb::game::mob_stat              stat;

    mob(fb::game::server& server, const fb::model::mob& model, const initial_params& params);
    ~mob();

private:
    void                            detach_owner();
    async::task<void>               drop_items();
    [[nodiscard]] async::task<void> AI(const fb::model::datetime& now);
    [[nodiscard]] async::task<bool> act(fb::lua::context::guard lua, int argc);
    [[nodiscard]] async::task<bool> cast_skill();
    static bool                     is_cardinally_adjacent(const fb::model::point16_t& a, const fb::model::point16_t& b);
    static bool                     is_cover_barrier_cell(const fb::model::point16_t& cell, const fb::model::point16_t& cover_center);
    bool                            cover_blocks_move(const fb::game::map& map, const fb::model::point16_t& from, const fb::model::point16_t& to) const;
    void                            hit(uint64_t value, const std::shared_ptr<life>& attacker, const damage_opts& opts, damage_settle& settle) override;
    void                            notify_damage(const std::shared_ptr<life>& attacker, uint64_t amount);
    void                            on_map_entered(fb::game::map& map) override;
    void                            on_map_left(fb::game::map& map) override;
    void                            unlink_part(mob& part);
    [[nodiscard]] async::task<void> drop_model_items(const fb::model::mob& model, const fb::model::point16_t& position, std::vector<uint32_t>& oids);
    [[nodiscard]] async::task<void> drop_held_items(std::vector<uint32_t>& oids);

protected:
    script_hooks::ptr strike_hooks() const override final;

public:
    const fb::model::mob& model() const override;
    spawn_type            type() const;

    bool                            targetable(const fb::game::life& target) const;
    bool                            near_target(const std::shared_ptr<fb::game::life>& target, DIRECTION& out) const;
    [[nodiscard]] async::task<bool> move_step(const fb::model::point16_t& position);

    bool                                         ready(const fb::model::datetime& now) const;
    [[nodiscard]] async::task<void>              action(fb::model::datetime now);
    const fb::model::datetime&                   action_time() const;
    void                                         action_time(const fb::model::datetime& dt);
    std::shared_ptr<fb::game::life>              target() const;
    void                                         target(std::shared_ptr<fb::game::life> value);
    void                                         provoke(std::shared_ptr<fb::game::life> target);
    std::shared_ptr<fb::game::life>              oblivion() const;
    void                                         oblivion(std::shared_ptr<fb::game::life> value);
    virtual bool                                 available() const;
    uint64_t                                     normal_attack_damage(MOB_SIZE size) const override final;
    const character*                             controller() const override final;
    void                                         kill(DESTROY_TYPE destroy_type = DESTROY_TYPE::DEFAULT) override final;
    async::task<void>                            damage_to(const damage_list& targets) override final;
    async::task<void>                            damage_to(const damage_list& targets, const damage_opts& opts) override final;
    [[nodiscard]] async::task<void>              die();
    async::task<void>                            teardown(DESTROY_TYPE destroy_type) override final;
    void                                         assert_thread() const override final;
    [[nodiscard]] async::task<bool>              move(DIRECTION direction) override final;
    const item_vector_t&                         items() const;
    bool                                         push_item(std::shared_ptr<fb::game::item> item);
    fb::game::rezen*                             spawn_rezen() const;
    bool                                         hidden() const override final;
    bool                                         hidden(const fb::game::object& target) const override final;
    void                                         hidden(bool enabled);
    bool                                         blocks(const fb::game::object& mover) const override final;
    bool                                         blocks(ROLE role) const override final;
    object_ptr                                   hit_target() override final;
    appearance_ptr                               appearance() const override;
    bool                                         portrait() const override;
    std::string                                  name() const override;
    void                                         custom_name(std::string_view value);
    const std::optional<character_appearance<>>& mimicry() const;
    void                                         mimicry(std::optional<character_appearance<>> value);
    void                                         override_vitals(uint64_t hp, uint64_t mp);
    std::optional<uint64_t>                      override_hp() const;
    std::optional<uint64_t>                      override_mp() const;
    bool                                         add_part(const std::shared_ptr<mob>& part);
    parts_vector_t                               parts() const;
    std::shared_ptr<mob>                         body() const;
    bool                                         has_parts() const;
    bool                                         hitbox() const;
    bool                                         sums_parts_hp() const;
    void                                         parts_mode(MOB_PARTS_MODE mode);
    MOB_PARTS_MODE                               parts_mode() const;
    uint64_t                                     total_exp() const;
};

struct mob::listener_t : public virtual fb::game::life::listener_t
{ };

} // namespace fb::game

#endif // !__MOB_H__
