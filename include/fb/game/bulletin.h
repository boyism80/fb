#ifndef __BULLETIN_H__
#define __BULLETIN_H__

#include <fb/model/model.h>

#include <list>
#include <string>
#include <string_view>
#include <vector>

#include <stdint.h>

namespace fb::game {

using namespace fb::model::enum_value;

class character;

class bulletin
{
public:
    struct article;
    struct field;

    character& owner;

    bulletin(character& owner);
    ~bulletin() = default;

    void show();
    void show(const fb::model::bulletin& model, const std::list<article>& articles, BULLETIN_BUTTON_ENABLE flag);
    void show(const article& article, BULLETIN_BUTTON_ENABLE flag);
    void form(const std::vector<field>& fields);
    void message(std::string_view message, bool success, BULLETIN_MESSAGE_TYPE action);
};

struct bulletin::article
{
    uint32_t    id       = 0;
    uint32_t    section  = 0;
    uint32_t    user     = 0;
    uint8_t     month    = 0;
    uint8_t     day      = 0;
    std::string uname    = "";
    std::string title    = "";
    std::string contents = "";
    bool        next     = false;
};

struct bulletin::field
{
    std::string name;
    std::string value;
    bool        single  = true;
    uint8_t     size    = 0;
    bool        newline = true;
};

} // namespace fb::game

#endif // !__BULLETIN_H__
