#ifndef __SPELL_H__
#define __SPELL_H__

#include <async/task.h>
#include <fb/game/inventory.h>
#include <fb/lua.h>
#include <fb/model/model.h>
#include <fb/protocol/flatbuffer/protocol.h>

#include <cstdint>
#include <memory>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace fb::game {

class server;
class object;
class life;

class spell : public lua::luable
{
public:
    LUA_PROTOTYPE

private:
    fb::model::datetime _next;
    uint32_t            _model_id = 0;

public:
    const fb::game::server& server;
    const fb::game::life&   owner;

    spell(const fb::game::server& server, const fb::game::life& owner, const fb::model::spell& model, uint16_t delay = 0);
    spell(const fb::game::server& server, const fb::game::life& owner, const fb::model::spell& model, const fb::model::datetime& next);
    ~spell();

    const fb::model::spell&    model() const;
    void                       delay(uint16_t value);
    uint16_t                   delay() const;
    const fb::model::datetime& next() const;
};

class spells : public fb::game::inventory<fb::game::spell>
{
public:
    using super = fb::game::inventory<fb::game::spell>;

    struct listener_t;

private:
    std::weak_ptr<fb::game::life> _owner;

public:
    spells();
    ~spells();

    void                             owner(std::shared_ptr<fb::game::life> owner);
    std::shared_ptr<fb::game::life>  owner() const;
    std::shared_ptr<fb::game::spell> find(std::string_view name, std::string_view loc) const;
    std::shared_ptr<fb::game::spell> find(const fb::model::spell& model) const;

    uint8_t add(std::shared_ptr<fb::game::spell> element);
    uint8_t add(std::shared_ptr<fb::game::spell> element, uint8_t index) override;
    uint8_t add(const fb::model::spell& model, uint8_t slot, uint16_t delay);
    uint8_t add(const fb::model::spell& model);
    bool    remove(uint8_t index) override;
    bool    swap(uint8_t src, uint8_t dst) override;

    std::vector<fb::protocol::internal::Spell> to_protocol(uint32_t user) const;
    void                                       load(const std::vector<fb::protocol::internal::Spell>& rows);
};

struct spells::listener_t
{
    virtual void on_spell_update(life& me, uint8_t index) = 0;
    virtual void on_spell_remove(life& me, uint8_t index) = 0;
    virtual void on_spell_delay(life& me, spell& spell)   = 0;
};

struct strike_effect
{
    float   rate        = 1.0f;
    bool    side        = false;
    bool    back        = false;
    uint8_t swings      = 0;
    bool    fade_hit    = false;
    bool    fade_action = false;
};

class buff : public ::fb::lua::luable
{
public:
    LUA_PROTOTYPE

    friend class buffs;

private:
    fb::model::timespan _duration;
    uint32_t            _model_id = 0;
    bool                _leaving  = false;
    strike_effect       _strike;

public:
    const fb::game::server&               server;
    const std::weak_ptr<fb::game::object> owner;
    const std::weak_ptr<fb::game::object> caster;
    const fb::model::datetime             start;

    buff(const fb::game::server& server, const fb::model::spell& model, const std::weak_ptr<fb::game::object>& owner, const std::weak_ptr<fb::game::object>& caster, uint32_t seconds);
    ~buff();

private:
    void remaining(const fb::model::timespan& value);

public:
    const fb::model::spell&    model() const;
    const fb::model::timespan& duration() const;
    fb::model::timespan        remaining() const;
    bool                       leaving() const;
    const strike_effect&       strike() const;
    void                       strike(const strike_effect& value);
};

class buffs : private std::unordered_map<uint32_t, std::shared_ptr<buff>>
{
private:
    using super = std::unordered_map<uint32_t, std::shared_ptr<buff>>;

    fb::game::object& _owner;

public:
    using super::begin;
    using super::cbegin;
    using super::cend;
    using super::end;
    using super::erase;
    using super::insert;
    using super::size;

    buffs(fb::game::object& owner);
    buffs(const buffs& other);
    ~buffs();

private:
    bool push_back(const std::shared_ptr<buff>& buff);

public:
    std::shared_ptr<buff> find(uint32_t id) const;

    bool                                             contains(uint32_t id) const;
    bool                                             contains(const fb::model::spell& model) const;
    void                                             discard_expired(uint32_t id);
    bool                                             renew(uint32_t id, uint32_t seconds);
    [[nodiscard]] async::task<std::shared_ptr<buff>> push_back(const fb::model::spell& spell, uint32_t seconds, const std::shared_ptr<fb::game::object>& caster = nullptr);
    [[nodiscard]] async::task<bool>                  remove(uint32_t id);
    [[nodiscard]] async::task<bool>                  remove(const fb::model::spell& spell);
    strike_effect                                    strike() const;
    async::task<void>                                fade(bool hit);

    std::shared_ptr<buff> operator[] (uint32_t id) const;
};

} // namespace fb::game

#endif // !__SPELL_H__
