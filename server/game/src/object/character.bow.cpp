#include <fb/game/character.h>

#include <fb/game/server.h>

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <exception>
#include <memory>
#include <optional>
#include <utility>
#include <vector>

using namespace fb::game;

using attack_value = fb::model::const_value::attack;

character::bow::bow(character& owner) :
    _owner(owner)
{ }

bool character::bow::armed() const
{
    if (this->_owner.map() == nullptr || this->_owner.alive() == false)
        return false;

    auto weapon = this->_owner.items.weapon();
    if (weapon == nullptr || weapon->model().shot.has_value() == false)
        return false;

    auto shield = this->_owner.items.shield();
    return shield != nullptr && shield->model().quiver();
}

float character::bow::rate(uint8_t power, const fb::model::timespan& elapsed) const
{
    auto drawn = static_cast<double>(elapsed.total_milliseconds()) / attack_value::BOW_DRAW_TIME.total_milliseconds();
    auto sent  = static_cast<double>(power) / attack_value::BOW_MAX_POWER;
    auto ratio = std::clamp(std::min(drawn, sent), 0.0, 1.0);
    return static_cast<float>(std::lerp(attack_value::BOW_MIN_RATE, attack_value::BOW_MAX_RATE, ratio));
}

bool character::bow::covers(SHOT shot, const life& centre, const life& target) const
{
    if (shot == SHOT::TARGET)
        return &target == &centre;

    auto& to = target.position();
    if (shot == SHOT::AROUND)
        return std::abs(to.x - centre.position().x) <= 1 && std::abs(to.y - centre.position().y) <= 1;

    auto& from    = this->_owner.position();
    auto  dx      = to.x - from.x;
    auto  dy      = to.y - from.y;
    auto  forward = 0;
    auto  aside   = 0;
    switch (this->_owner.direction())
    {
    case DIRECTION::TOP:
        forward = -dy;
        aside   = dx;
        break;

    case DIRECTION::RIGHT:
        forward = dx;
        aside   = dy;
        break;

    case DIRECTION::BOTTOM:
        forward = dy;
        aside   = dx;
        break;

    default:
        forward = -dx;
        aside   = dy;
        break;
    }

    return forward > 0 && std::abs(aside) <= (shot == SHOT::LANES ? 1 : 0);
}

std::vector<std::shared_ptr<life>> character::bow::candidates(const std::vector<uint32_t>& oids) const
{
    auto found  = this->_owner.sight_in(this->_owner.strike_type());
    auto result = std::vector<std::shared_ptr<life>>{};
    for (auto oid : oids)
    {
        auto picked = std::find_if(found.begin(), found.end(), [oid](auto& x) {
            return x->oid() == oid;
        });

        if (picked == found.end())
            continue;

        auto target = std::static_pointer_cast<life>(*picked);
        found.erase(picked);
        if (target->alive())
            result.push_back(target);
    }

    return result;
}

std::vector<life::strike_target> character::bow::targets(SHOT shot, const std::vector<uint32_t>& oids) const
{
    auto best = std::vector<strike_target>{};
    auto sent = this->candidates(oids);
    for (auto& centre : sent)
    {
        auto covered = std::vector<strike_target>{};
        for (auto& target : sent)
        {
            if (this->covers(shot, *centre, *target))
                covered.push_back({target, FACING::FRONT, attack_value::BOW_SOUND});
        }

        if (covered.size() > best.size())
            best = std::move(covered);
    }

    return best;
}

uint8_t character::bow::mode() const
{
    static constexpr uint8_t FULL = 0x80;

    auto weapon = this->_owner.items.weapon();
    if (weapon == nullptr || this->_owner.ui_mode != fb::protocol::CLIENT_UI_MODE::NEW)
        return 0;

    auto& model = weapon->model();
    if (model.shot.has_value() == false)
        return 0;

    return static_cast<uint8_t>(model.shot.value()) | (model.quick ? FULL : 0);
}

std::optional<fb::model::timespan> character::bow::elapsed() const
{
    if (this->_drawn.has_value() == false)
        return std::nullopt;

    auto weapon  = this->_owner.items.weapon();
    auto elapsed = this->_owner.server.now() - this->_drawn.value();
    if (weapon != nullptr && weapon->model().quick)
        return elapsed + attack_value::BOW_DRAW_TIME;
    else
        return elapsed;
}

void character::bow::draw()
{
    try
    {
        this->_owner.assert_state({STATE::RIDING, STATE::GHOST});
        if (this->armed())
        {
            this->_drawn = this->_owner.server.now();
            this->_owner.action(ACTION::DRAW, DURATION::ATTACK);
            return;
        }
    }
    catch (const std::exception& e)
    {
        this->_owner.message(e.what());
    }

    this->_drawn.reset();
    this->_owner.action(ACTION::RELEASE, DURATION::ATTACK);
}

async::task<void> character::bow::shoot(uint8_t power, std::vector<uint32_t> oids)
{
    auto elapsed = this->elapsed();
    if (elapsed.has_value() == false)
        co_return;

    if (this->armed() == false)
    {
        this->cancel();
        co_return;
    }

    this->_drawn.reset();
    this->_owner.listener.on_shoot(this->_owner);
    this->_owner.swing_sound();

    auto shot = this->_owner.items.weapon()->model().shot.value();
    co_await this->_owner.swing(
        DURATION::ATTACK,
        [this, shot, &oids](const strike_effect&) {
            return this->targets(shot, oids);
        },
        this->rate(power, elapsed.value()));
    std::ignore = co_await this->_owner.items.wear_down(EQUIPMENT_PARTS::SHIELD, 1);
}

void character::bow::cancel()
{
    if (this->_drawn.has_value() == false)
        return;

    this->_drawn.reset();
    this->_owner.action(ACTION::RELEASE, DURATION::ATTACK);
}
