#ifndef __LIFE_H__
#define __LIFE_H__

#include <fb/game/crowd_control.h>
#include <fb/game/object.h>
#include <fb/game/script_hooks.h>
#include <fb/game/stat.h>

#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace fb::game {

class mob;
class character;

class life : public object
{
public:
    LUA_PROTOTYPE

    struct listener_t;
    struct initial_params;
    class batch_update_guard;

    struct damage_opts
    {
        bool  critical = false;
        float rate     = 1.0f;
        bool  physical = true;
        bool  fixed    = false;
        bool  notify   = true;
        bool  shared   = false;
    };

    using damage_target    = std::pair<std::shared_ptr<life>, uint64_t>;
    using damage_list      = std::vector<damage_target>;
    using mob_vector       = std::vector<std::shared_ptr<mob>>;
    using character_vector = std::vector<std::shared_ptr<character>>;

    struct damage_settle
    {
        mob_vector       dead_mobs;
        character_vector dead_characters;
        character_vector worn_characters;
    };

    enum class FACING : uint8_t
    {
        FRONT,
        SIDE,
        BACK
    };

    struct strike_target
    {
        std::shared_ptr<life>   target;
        FACING                  facing;
        std::optional<uint16_t> sound;
    };

    using strike_finder = std::function<std::vector<strike_target>(const strike_effect&)>;

protected:
    uint32_t           _damage_rate       = 1000;
    uint32_t           _skill_damage_rate = 1000;
    uint32_t           _damage_derate     = 1000;
    bool               _paralysis         = false;
    bool               _invincible        = false;
    bool               _cover             = false;
    bool               _delirious         = false;
    bool               _confused          = false;
    bool               _batch_mode        = false;
    UPDATE_STATE_LEVEL _pending_update    = UPDATE_STATE_LEVEL::MINIMUM;

public:
    listener_t&      listener;
    fb::game::spells spells;
    fb::game::stat&  stat;
    crowd_control    cc = crowd_control(*this);

protected:
    life(fb::game::server& server, const fb::model::life& model, fb::game::stat& stat, const initial_params& params);
    virtual ~life();

    damage_settle                      damage_targets(const damage_list& targets, const damage_opts& opts, std::shared_ptr<life> attacker);
    async::task<void>                  settle_deaths(fb::actor::ref<life> killer, mob_vector dead);
    virtual async::task<void>          reward_kill(uint32_t id, const mob_vector& mobs);
    async::task<void>                  invoke_on_mob_damaged(const damage_list& targets);
    async::task<void>                  invoke_on_buff_damaged(const damage_list& targets);
    async::task<void>                  settle_character_deaths(const character_vector& dead, std::shared_ptr<life> killer);
    async::task<void>                  settle_wear(const character_vector& worn);
    virtual async::task<void>          on_swing(uint32_t attack_count);
    virtual script_hooks::ptr          strike_hooks() const;
    void                               on_hit(const std::shared_ptr<life>& you);
    virtual OBJECT_TYPE                strike_type() const;
    virtual std::vector<strike_target> strike_targets(const std::shared_ptr<life>& victim, const strike_effect& effect) const;
    virtual void                       swing_sound();
    virtual float                      enchant_rate() const;
    virtual const character*           controller() const;
    async::task<uint32_t>              strike(const strike_target& target, float rate);
    async::task<void>                  swing(DURATION duration, strike_finder finder, float rate = 1.0f);

public:
    const fb::model::life&    model() const override;
    virtual void              on_init() override;
    virtual async::task<void> attack(DURATION duration = DURATION::ATTACK, std::shared_ptr<life> victim = nullptr);
    virtual void              hit(uint64_t value, const std::shared_ptr<life>& attacker, const damage_opts& opts, damage_settle& settle);
    virtual uint64_t          exp() const;
    virtual void              update(UPDATE_STATE_LEVEL value = UPDATE_STATE_LEVEL::EXP_MONEY | UPDATE_STATE_LEVEL::CROWD_CONTROL);
    void                      update_hp(uint64_t diff, bool critical, bool notify = true);
    batch_update_guard        batch_update();
    virtual void              kill(DESTROY_TYPE destroy_type = DESTROY_TYPE::DEFAULT);
    virtual void              handle_death(std::shared_ptr<fb::game::object> killer = nullptr);
    virtual async::task<void> damage_to(const damage_list& targets);
    virtual async::task<void> damage_to(const damage_list& targets, const damage_opts& opts);
    async::task<void>         damage(uint64_t value, const damage_opts& opts);
    virtual bool              alive() const;
    bool                      active(fb::game::spell& spell);
    bool                      active(fb::game::spell& spell, uint32_t oid);
    bool                      active(fb::game::spell& spell, std::string_view message);
    bool                      active(fb::game::spell& spell, fb::game::object& to);
    bool                      active(fb::game::spell& spell, const std::vector<uint16_t>& numbers);
    bool                      active(fb::game::spell& spell, fb::game::item& item);
    bool                      active(const fb::model::spell& model);
    bool                      active(const fb::model::spell& model, fb::game::object& to);
    virtual void              action(ACTION action, DURATION duration, uint8_t sound = 0x00);
    virtual uint64_t          normal_attack_damage(MOB_SIZE size) const = 0;
    virtual bool              calculate_critical(life& you) const;
    virtual uint64_t          calculate_damage(uint64_t damage, const life& you, bool critical, float rate = 1.0f, bool physical = true) const;
    virtual bool              calculate_miss(life& you, FACING facing) const;
    bool                      harmable(const life& you) const;
    bool                      harmable(const character& you) const;
    uint32_t                  damage_rate() const;
    void                      damage_rate(uint32_t value);
    uint32_t                  skill_damage_rate() const;
    void                      skill_damage_rate(uint32_t value);
    uint32_t                  damage_derate() const;
    void                      damage_derate(uint32_t value);
    void                      paralysis(bool value);
    bool                      paralysis() const;
    void                      invincible(bool value);
    bool                      invincible() const;
    void                      cover(bool value);
    bool                      cover() const;
    void                      delirious(bool value);
    bool                      delirious() const;
    void                      confused(bool value);
    bool                      confused() const;
    virtual void              chat(std::string_view message, CHAT_TYPE chat_type = CHAT_TYPE::NORMAL, bool decorate = true) override;
};

struct life::listener_t : public virtual fb::game::object::listener_t, public virtual fb::game::spells::listener_t
{
    virtual void on_action(life& me, ACTION action, DURATION duration, uint8_t sound) = 0;
    virtual void on_attack(life& me, DURATION duration = DURATION::ATTACK)            = 0;
    virtual void on_dead(life& me, std::shared_ptr<fb::game::object> you)             = 0;
    virtual void on_update_hp(life& me, uint64_t diff, bool critical)                 = 0;
};

/**
 * RAII guard that defers and batches consecutive update() calls into a single packet.
 * All update() invocations while the guard is alive are accumulated using bitwise OR.
 * The accumulated update is flushed when the guard goes out of scope.
 *
 * Usage:
 * @code
 * {
 *     auto batch = character.batch_update();
 *     character.stat.base_str(10);  // no packet
 *     character.stat.hp(500);       // no packet
 *     character.stat.mp(300);       // no packet
 * }  // single combined packet sent here
 * @endcode
 */
class life::batch_update_guard
{
    life& _owner;

public:
    explicit batch_update_guard(life& owner);
    batch_update_guard(const batch_update_guard&) = delete;
    batch_update_guard(batch_update_guard&&)      = delete;
    ~batch_update_guard();

    batch_update_guard& operator= (const batch_update_guard&) = delete;
    batch_update_guard& operator= (batch_update_guard&&)      = delete;
};

struct life::initial_params : public fb::game::object::initial_params
{ };

} // namespace fb::game

#endif // !__LIFE_H__
