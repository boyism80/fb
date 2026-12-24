#include <fb/bot/brain/brain.h>

#include <fb/bot/game_controller.h>
#include <fb/bot/integration/dialog_bot.h>
#include <fb/bot/integration/dialog_ext_bot.h>

#include <fb/logger.h>

#include <algorithm>
#include <chrono>
#include <exception>
#include <string>

using namespace fb::bot;
using namespace std::chrono_literals;

namespace game_reqs = fb::protocol::game::request;
namespace game_resp = fb::protocol::game::response;

constexpr auto TALK_TIMEOUT = 3s;
constexpr auto TALK_POLL    = 50ms;
constexpr auto DIALOG_CLOSE = uint32_t{0xFFFFFFFD};

async::task<brain::event> brain::talk(std::shared_ptr<game_bot> bot, std::shared_ptr<fb::protocol::header> opening, std::vector<answer> answers)
{
    using dialog_type     = fb::bot::integration::dialog_type;
    using dialog_ext_type = fb::bot::integration::dialog_ext_type;
    using list_type       = fb::game::dialog::list_type;
    using DIALOG_RESULT   = fb::model::enum_value::DIALOG_RESULT;

    auto settle = [bot]() -> async::task<void> {
        std::ignore = co_await bot->sync(TALK_TIMEOUT);
    };

    auto changed = [bot](uint32_t before) -> bool {
        auto menu = std::optional<fb::bot::integration::dialog_bot>{};
        auto ext  = std::optional<fb::bot::integration::dialog_ext_bot>{};
        return bot->last_dialog(menu, ext) != before;
    };

    auto replied = [this, bot, settle, changed](uint32_t before) -> async::task<bool> {
        auto deadline = std::chrono::steady_clock::now() + TALK_TIMEOUT;
        auto field    = bot->map();
        co_await settle();
        while (changed(before) == false && bot->aborted() == false && bot->map() == field && this->active(bot->id) && std::chrono::steady_clock::now() < deadline)
        {
            co_await bot->thread()->sleep(TALK_POLL);
        }

        co_await settle();
        co_return changed(before);
    };

    if (opening != nullptr)
    {
        auto closed     = std::optional<fb::bot::integration::dialog_bot>{};
        auto closed_ext = std::optional<fb::bot::integration::dialog_ext_bot>{};
        auto before     = bot->last_dialog(closed, closed_ext);
        this->act(bot->id, "talk");
        bot->send(*opening);
        auto opened = co_await replied(before);
        if (bot->aborted())
            co_return event{"TRANSFERRED", bot->map(), bot->position()};
        else if (opened == false)
            co_return event{"NO_DIALOG", bot->map(), bot->position()};
    }
    else if (this->talking(*bot) == false)
    {
        co_return event{"NO_DIALOG", bot->map(), bot->position()};
    }

    auto index  = size_t{0};
    auto result = std::string{"DONE"};
    while (true)
    {
        auto menu = std::optional<fb::bot::integration::dialog_bot>{};
        auto ext  = std::optional<fb::bot::integration::dialog_ext_bot>{};
        auto seq  = bot->last_dialog(menu, ext);

        auto asked   = menu.has_value() && (menu->type == dialog_type::menu || menu->type == dialog_type::menu_no_ext || menu->type == dialog_type::pursuit);
        auto stored  = menu.has_value() && menu->type == dialog_type::item;
        auto carried = menu.has_value() && menu->type == dialog_type::slot;
        auto typed   = menu.has_value() && (menu->type == dialog_type::input || menu->type == dialog_type::input_no_ext);
        auto listed  = ext.has_value() && (ext->type == dialog_ext_type::list || ext->type == dialog_ext_type::list_no_msg);
        auto paged   = ext.has_value() && ext->normal_button_next;

        if (this->active(bot->id) == false)
        {
            result = "INTERRUPTED";
            break;
        }
        else if ((asked || stored || carried || typed || listed) && index >= answers.size())
        {
            result = "UNANSWERED";
            break;
        }
        else if (asked)
        {
            auto& chosen = answers[index++];
            this->act(bot->id, "talk");
            auto type = menu->type == dialog_type::pursuit ? fb::game::dialog::type::PURSUIT : fb::game::dialog::type::MENU;
            auto name = chosen.name.empty() && chosen.index > 0 && chosen.index <= menu->menu_menus.size() ? menu->menu_menus[chosen.index - 1] : chosen.name;
            bot->send(*bot->make<game_reqs::dialog>(type, uint8_t{0}, std::string{}, chosen.index, uint16_t{0}, name));
        }
        else if (stored)
        {
            auto& chosen = answers[index++];
            auto  named  = std::find_if(menu->item_items.begin(), menu->item_items.end(), [&chosen](const auto& item) {
                return item.name == chosen.name;
            });
            if (named == menu->item_items.end())
            {
                result = "UNLISTED";
                break;
            }

            this->act(bot->id, "talk");
            bot->send(*bot->make<game_reqs::dialog>(fb::game::dialog::type::ITEM, uint8_t{0}, std::string{}, uint16_t{0}, uint16_t{0}, chosen.name));
        }
        else if (carried)
        {
            auto& chosen = answers[index++];
            if (std::find(menu->slot_slots.begin(), menu->slot_slots.end(), chosen.index) == menu->slot_slots.end())
            {
                result = "UNLISTED";
                break;
            }

            this->act(bot->id, "talk");
            bot->send(*bot->make<game_reqs::dialog>(fb::game::dialog::type::SLOT, uint8_t{0}, std::string{}, chosen.index, uint16_t{0}, std::string{}));
        }
        else if (typed)
        {
            auto& chosen = answers[index++];
            this->act(bot->id, "talk");
            bot->send(*bot->make<game_reqs::dialog>(fb::game::dialog::type::INPUT_NO_EXT, uint8_t{0}, chosen.name, uint16_t{0}, uint16_t{0}, std::string{}));
        }
        else if (listed)
        {
            auto& chosen = answers[index++];
            auto  named  = std::find(ext->list_lists.begin(), ext->list_lists.end(), chosen.name);
            auto  picked = chosen.name.empty() ? chosen.index : static_cast<uint16_t>(named - ext->list_lists.begin() + 1);
            if (chosen.name.empty() == false && named == ext->list_lists.end())
            {
                result = "UNANSWERED";
                break;
            }

            this->act(bot->id, "talk");
            bot->send(*bot->make<game_reqs::dialog_list>(list_type::LIST, uint8_t{0}, std::string{}, picked, DIALOG_RESULT::NEXT));
        }
        else if (paged)
        {
            bot->send(*bot->make<game_reqs::dialog_list>(list_type::TEXT, static_cast<uint8_t>(DIALOG_RESULT::NEXT), std::string{}, uint16_t{0}, DIALOG_RESULT::NEXT));
        }
        else
        {
            break;
        }

        auto followed = co_await replied(seq);
        if (bot->aborted())
            co_return event{"TRANSFERRED", bot->map(), bot->position()};

        if (followed == false)
            break;
    }

    bot->send(*bot->make<game_reqs::dialog_list>(list_type::TEXT, static_cast<uint8_t>(DIALOG_RESULT::QUIT), std::string{}, uint16_t{0}, DIALOG_RESULT::QUIT));
    bot->send(*bot->make<game_reqs::click>(DIALOG_CLOSE));
    co_await settle();
    this->close(*bot);
    fb::logger::debug("brain: bot_id={} talk {} after {} answers", bot->id, result, index);
    co_return event{result, bot->map(), bot->position()};
}
