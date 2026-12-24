#include <fb/game/character.h>

#include <fb/game/server.h>
#include <fb/logger.h>

#include <exception>
#include <string>
#include <utility>
#include <vector>

using namespace fb::game;

namespace internal_reqs = fb::protocol::internal::request;

character::whisper_block::whisper_block(character& owner) :
    _owner(owner)
{ }

void character::whisper_block::load(const std::vector<std::string>& names, bool confirmed)
{
    this->_names = {names.begin(), names.end()};
    if (confirmed)
        this->_unconfirmed.clear();
    else
        this->_unconfirmed = this->_names;
}

async::task<void> character::whisper_block::add(std::string name)
{
    this->_unconfirmed.erase(name);

    auto changed = false;
    if (name.empty() == false && this->_names.size() - this->_unconfirmed.size() < MAX_SIZE)
        changed = this->_names.insert(std::move(name)).second;

    if (changed || this->_unsaved)
        co_await this->save();
}

async::task<void> character::whisper_block::remove(std::string name)
{
    this->_unconfirmed.erase(name);
    if (this->_names.erase(name) > 0)
        co_await this->save();
}

async::task<void> character::whisper_block::discard_unconfirmed()
{
    if (this->_unconfirmed.empty())
        co_return;

    for (auto& name : this->_unconfirmed)
    {
        this->_names.erase(name);
    }

    this->_unconfirmed.clear();
    co_await this->save();
}

bool character::whisper_block::contains(const std::string& name) const
{
    return this->_names.contains(name);
}

async::task<void> character::whisper_block::save()
{
    this->_unsaved = false;

    auto weak  = this->_owner.weak_from_this_as<character>();
    auto saved = false;
    try
    {
        auto&  server = this->_owner.server;
        auto   names  = std::vector<std::string>(this->_names.begin(), this->_names.end());
        auto&& resp =
            co_await server.http.post("internal", "/in-game/whisper-block", internal_reqs::UpdateWhisperBlock{this->_owner.world(), this->_owner.id, names, server.ids.next()});
        saved = resp.success;
    }
    catch (std::exception& e)
    {
        fb::logger::warn("whisper block update failed: {}", e.what());
    }

    auto owner = weak.lock();
    if (owner != nullptr && saved == false)
        this->_unsaved = true;
}
