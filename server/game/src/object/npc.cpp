#include <fb/game/npc.h>

#include <fb/game/server.h>

#include <cstdint>
#include <memory>

using namespace fb::game;
using table = fb::model::table;

npc::npc(fb::game::server& server, const fb::model::npc& model) :
    fb::game::object(server, model, initial_params()),
    _soliloquy_time(random<uint16_t>(60, 120))
{ }

npc::npc(const npc& right) :
    object(right)
{ }

npc::~npc()
{ }

const fb::model::npc& npc::model() const
{
    return fb::model::table::npc[this->_model_id];
}

void fb::game::npc::soliloquy()
{
    auto& model = this->model();
    if (table::soliloquy->contains(model.id) == false)
        return;

    this->_soliloquy_time--;
    if (this->_soliloquy_time > 0)
        return;

    auto  soliloquy_table = table::soliloquy;
    auto& soliloquy       = soliloquy_table[model.id];
    auto  i               = random<uint16_t>(0, soliloquy.size() - 1);
    this->chat(soliloquy[i].message.has_value() ? fb::model::text(*soliloquy[i].message) : std::string{});
    this->_soliloquy_time = random<uint16_t>(60, 120);
}

void npc::assert_thread() const
{
    if (this->_map != nullptr)
        object::assert_thread();
    else
        return;
}

std::shared_ptr<fb::game::appearance> npc::appearance() const
{
    return this->model().create_appearance();
}

bool npc::portrait() const
{
    return this->model().appearance.has_value();
}