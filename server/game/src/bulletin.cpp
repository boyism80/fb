#include <fb/game/bulletin.h>

#include <fb/game/character.h>

#include <list>
#include <string_view>
#include <vector>

using namespace fb::game;
using namespace fb::model::enum_value;

bulletin::bulletin(character& owner) :
    owner(owner)
{ }

void bulletin::show()
{
    this->owner.listener.on_show_bulletin(this->owner);
}

void bulletin::show(const fb::model::bulletin& model, const std::list<article>& articles, BULLETIN_BUTTON_ENABLE flag)
{
    this->owner.listener.on_show_bulletin(this->owner, model, articles, flag);
}

void bulletin::show(const article& article, BULLETIN_BUTTON_ENABLE flag)
{
    this->owner.listener.on_show_bulletin(this->owner, article, flag);
}

void bulletin::form(const std::vector<field>& fields)
{
    this->owner.listener.on_show_bulletin_form(this->owner, fields);
}

void bulletin::message(std::string_view message, bool success, BULLETIN_MESSAGE_TYPE action)
{
    this->owner.listener.on_show_bulletin_message(this->owner, message, success, action);
}