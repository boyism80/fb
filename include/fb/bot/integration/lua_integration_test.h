#ifndef __BOT_INTEGRATION_LUA_INTEGRATION_TEST_H__
#define __BOT_INTEGRATION_LUA_INTEGRATION_TEST_H__

#include <fb/bot/brain/brain.h>
#include <fb/bot/game_bot.h>
#include <fb/bot/integration/test_case.h>
#include <fb/lua.h>

#include <chrono>
#include <cstdint>
#include <filesystem>
#include <memory>
#include <optional>
#include <string>
#include <unordered_map>
#include <vector>

struct lua_State;

namespace fb::bot::integration {

struct protocol_entry;

class lua_integration_test : public bot_integration_test, public fb::lua::luable
{
public:
    LUA_PROTOTYPE

    struct parallel_scenario_item
    {
        uint32_t bot_index;
        int      function_ref{LUA_NOREF};
    };

    struct scenario_item
    {
        int                                 function_ref{LUA_NOREF};
        std::vector<parallel_scenario_item> parallel;

        bool is_parallel() const
        {
            return this->parallel.empty() == false;
        }
    };

    struct suite_def
    {
        std::string                          name;
        uint32_t                             bot_count{1};
        std::vector<fb::bot::client_profile> clients;
        int                                  on_initialize_ref{LUA_NOREF};
        int                                  on_scenario_started_ref{LUA_NOREF};
        int                                  on_scenario_finished_ref{LUA_NOREF};
        int                                  on_parallel_scenario_started_ref{LUA_NOREF};
        int                                  on_parallel_scenario_finished_ref{LUA_NOREF};
        int                                  on_finished_ref{LUA_NOREF};
        int                                  should_skip_ref{LUA_NOREF};
        std::vector<scenario_item>           scenarios;
    };

private:
    struct hook_binding
    {
        int               lua_ref{LUA_NOREF};
        fb::lua::context* lua_ctx{nullptr};
        uint32_t          hook_id{0};
    };

    std::unique_ptr<fb::lua::root>                         _lua_root;
    std::string                                            _script_path;
    suite_def                                              _suite;
    std::unordered_map<uint8_t, std::vector<hook_binding>> _hook_refs;
    std::vector<std::shared_ptr<fb::bot::brain>>           _brains;

public:
    struct discovered_script
    {
        std::filesystem::path    path;
        bool                     serial{false};
        bool                     extra_slot{false};
        std::vector<std::string> labels;
    };

    // clang-format off
    lua_integration_test(game_bot_controller& controller, std::filesystem::path script_path, bool serial = false, bool extra_slot = false);
    ~lua_integration_test() override;
    // clang-format on

    static std::vector<discovered_script> catalog();
    static std::vector<discovered_script> discover_scripts();
    static uint32_t                       peek_bot_count(const std::filesystem::path& script_path);
    static void                           select(std::vector<std::string> names, std::string label);

    void capture_suite(lua_State* L, int table_index);

    static int builtin_brain_new(lua_State* L);

    void push_ctx(fb::lua::context& ctx);
    void push_bot(fb::lua::context& ctx, std::shared_ptr<fb::bot::game_bot> bot);
    void register_opcode_hook(uint8_t opcode, int lua_ref, const protocol_entry* entry, fb::lua::context* lua_ctx);
    void unhook_opcode(uint8_t opcode);

    async::task<void> do_sleep(std::chrono::milliseconds duration);

    std::string name() const override;
    std::string key() const override;

    fb::bot::client_profile profile(uint32_t slot) const override;
    async::task<void>       on_activated(game_bot_controller& controller) override;

protected:
    generator<scenario_t> on_generate_scenario() override;
    async::task<void>     on_initialize(game_bot_controller& controller) override;
    async::task<void>     on_scenario_started(uint32_t scenario_index) override;
    async::task<void>     on_scenario_finished(uint32_t scenario_index) override;
    async::task<void>     on_parallel_scenario_started(uint32_t id) override;
    async::task<void>     on_parallel_scenario_finished(uint32_t id) override;
    async::task<void>     on_finished() override;
    async::task<bool>     check_should_skip() override;

private:
    static int       lua_register_test(lua_State* L);
    static int       lua_localhost(lua_State* L);
    static int       lua_test_suite(lua_State* L);
    static void      append_package_path(lua_State* L, const char* path);
    static suite_def parse_suite_table(lua_State* L, int table_index);
    static void      release_suite_refs(lua_State* L, suite_def& suite);

    void init_lua();
    void load_script();
    void release_lua_refs();
    void clear_all_hooks();

    // clang-format off
    async::task<bool> run_lua_function(int func_ref);
    async::task<void> run_lua_void(int func_ref, std::optional<uint32_t> extra_arg = std::nullopt);
    async::task<void> invoke_lua_hook(int lua_ref, fb::bot::game_bot& bot, const fb::protocol::header& header, const protocol_entry* entry);
    // clang-format on
};

} // namespace fb::bot::integration

#endif
