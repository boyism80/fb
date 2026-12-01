#ifndef FB_GAME_BUILTIN_CHARACTER_H
#define FB_GAME_BUILTIN_CHARACTER_H

#include <fb/game/character.h>

namespace fb::game::builtin {

struct character
{
    static int builtin_uid(lua_State* L);
    static int builtin_hair(lua_State* L);
    static int builtin_face(lua_State* L);
    static int builtin_ridable_id(lua_State* L);
    static int builtin_color(lua_State* L);
    static int builtin_client_version(lua_State* L);
    static int builtin_ui_mode(lua_State* L);
    static int builtin_gender(lua_State* L);
    static int builtin_money(lua_State* L);
    static int builtin_money_free_space(lua_State* L);
    static int builtin_item_free_space(lua_State* L);
    static int builtin_exp(lua_State* L);
    static int builtin_add_exp(lua_State* L);
    static int builtin_item(lua_State* L);
    static int builtin_item_by_uid(lua_State* L);
    static int builtin_items(lua_State* L);
    static int builtin_has_items(lua_State* L);
    static int builtin_equipments(lua_State* L);
    static int builtin_equipment_off(lua_State* L);
    static int builtin_item_drop(lua_State* L);
    static int builtin_mkitem(lua_State* L);
    static int builtin_rmitem(lua_State* L);
    static int builtin_exchange(lua_State* L);
    static int builtin_consume(lua_State* L);
    static int builtin_rename_weapon(lua_State* L);
    static int builtin_drop_escrow_items(lua_State* L);
    static int builtin_hold_lock(lua_State* L);
    static int builtin_state(lua_State* L);
    static int builtin_revive(lua_State* L);
    static int builtin_mimic(lua_State* L);
    static int builtin_class(lua_State* L);
    static int builtin_promotion(lua_State* L);
    static int builtin_level(lua_State* L);
    static int builtin_assert(lua_State* L);
    static int builtin_role(lua_State* L);
    static int builtin_log_command(lua_State* L);
    static int builtin_shout(lua_State* L);
    static int builtin_repair_cost(lua_State* L);
    static int builtin_repair(lua_State* L);
    static int builtin_deposited_money(lua_State* L);
    static int builtin_deposit_money(lua_State* L);
    static int builtin_withdraw_money(lua_State* L);
    static int builtin_stored_item(lua_State* L);
    static int builtin_store_item(lua_State* L);
    static int builtin_retrieve_item(lua_State* L);
    static int builtin_group(lua_State* L);
    static int builtin_create_group(lua_State* L);
    static int builtin_clan(lua_State* L);
    static int builtin_create_clan(lua_State* L);
    static int builtin_destroy_clan(lua_State* L);
    static int builtin_achievements(lua_State* L);
    static int builtin_achievement(lua_State* L);
    static int builtin_push_achievement(lua_State* L);
    static int builtin_erase_achievement(lua_State* L);
    static int builtin_whisper(lua_State* L);
    static int builtin_send_mail(lua_State* L);
    static int builtin_nation(lua_State* L);
    static int builtin_option(lua_State* L);
    static int builtin_weapon(lua_State* L);
    static int builtin_title(lua_State* L);
    static int builtin_gain(lua_State* L);
    static int builtin_weapon_damage(lua_State* L);
    static int builtin_detect(lua_State* L);
    static int builtin_spawn_mob(lua_State* L);
    static int builtin_spawn_clone(lua_State* L);
    static int builtin_spawned_mobs(lua_State* L);
    static int builtin_clear_clones(lua_State* L);
    static int builtin_base_hp(lua_State* L);
    static int builtin_base_mp(lua_State* L);
    static int builtin_base_str(lua_State* L);
    static int builtin_base_dex(lua_State* L);
    static int builtin_base_int(lua_State* L);
    static int builtin_base_dam(lua_State* L);
    static int builtin_base_hit(lua_State* L);
    static int builtin_base_speed(lua_State* L);
    static int builtin_armor_color(lua_State* L);
    static int builtin_weapon_color(lua_State* L);
    static int builtin_shield_color(lua_State* L);
    static int builtin_mkspell(lua_State* L);
    static int builtin_rmspell(lua_State* L);
    static int builtin_world(lua_State* L);
    static int builtin_world_map(lua_State* L);
    static int builtin_save(lua_State* L);
    static int builtin_return_point(lua_State* L);
    static int builtin_transfer_home(lua_State* L);
    static int builtin_transfer_to(lua_State* L);
    static int builtin_ad(lua_State* L);
    static int builtin_web(lua_State* L);
    static int builtin_timer(lua_State* L);
    static int builtin_delay(lua_State* L);
    static int builtin_birthday(lua_State* L);
    static int builtin_active(lua_State* L);
    static int builtin_super_hide(lua_State* L);
    static int builtin_trading(lua_State* L);
    static int builtin_natural_recovery(lua_State* L);
    static int builtin_divine_beast(lua_State* L);
    static int builtin_reputation(lua_State* L);
    static int builtin_evaluation(lua_State* L);
    static int builtin_dialog(lua_State* L);
    static int builtin_list(lua_State* L);
    static int builtin_input(lua_State* L);
    static int builtin_menu(lua_State* L);
    static int builtin_slot(lua_State* L);
    static int builtin_pursuit(lua_State* L);
    static int builtin_buy(lua_State* L);
    static int builtin_spell(lua_State* L);
    static int builtin_email(lua_State* L);
    static int builtin_dialog_0x30_10(lua_State* L);
    static int builtin_rezen_force(lua_State* L);
    static int builtin_quest(lua_State* L);
    static int builtin_var(lua_State* L);
    static int builtin_matchmaker(lua_State* L);
    static int builtin_start_quest(lua_State* L);
    static int builtin_remove_quest(lua_State* L);
    static int builtin_reward(lua_State* L);
    static int builtin_deposit_clan_money(lua_State* L);
    static int builtin_withdraw_clan_money(lua_State* L);
    static int builtin_send_system_mail(lua_State* L);
    static int builtin_send_storage_box(lua_State* L);
    static int builtin_check_storage_box(lua_State* L);
    static int builtin_storage_entries(lua_State* L);
    static int builtin_receive_storage_reward(lua_State* L);
    static int builtin_marketplace_list(lua_State* L);
    static int builtin_marketplace_cancel(lua_State* L);
    static int builtin_marketplace_clear(lua_State* L);
    static int builtin_marketplace_purchase(lua_State* L);
    static int builtin_marketplace_search(lua_State* L);
    static int builtin_marketplace_get_listings(lua_State* L);
    static int builtin_marriage(lua_State* L);
    static int builtin_marry(lua_State* L);
    static int builtin_divorce(lua_State* L);
    static int builtin_collection(lua_State* L);
    static int builtin_collection_unlock_all(lua_State* L);
    static int builtin_unknown_4f(lua_State* L);
    static int builtin_notice(lua_State* L);
    static int builtin_browser(lua_State* L);
    static int builtin_group_portrait(lua_State* L);
    static int builtin_web_map_markers(lua_State* L);
    static int builtin_web_map(lua_State* L);
    static int builtin_move_confirm_noscroll(lua_State* L);
    static int builtin_ui(lua_State* L);
    static int builtin_item_throw_confirm(lua_State* L);
    static int builtin_freeze(lua_State* L);
    static int builtin_friends_sync(lua_State* L);
    static int builtin_c2s_relay(lua_State* L);
    static int builtin_user_info(lua_State* L);
    static int builtin_popup_message(lua_State* L);
    static int builtin_popup_input(lua_State* L);
    static int builtin_holyday_screen(lua_State* L);

private:
    using repair_entries    = std::vector<std::pair<fb::actor::ref<fb::game::item>, double>>;
    using storage_rejection = std::pair<std::string, uint32_t>;

    // clang-format off
    static std::optional<storage_rejection>         read_storage_box(lua_State* L, int index, std::vector<fb::model::dsl>& attachments);
    static repair_entries                           read_repair_entries(lua_State* L, int index);
    static std::optional<fb::game::dialog::speaker> read_speaker(lua_State* L, int index);
    static std::optional<uint64_t>                  repair_cost(fb::game::character& ch, const repair_entries& entries, std::vector<std::shared_ptr<fb::game::equipment>>& targets, uint64_t minimum);
    static int                                      exchange(lua_State* L, int cost_index, int reward_index, int delete_type_index, bool boolean_result);
    static int                                      transfer_money(lua_State* L, bool deposit);
    // clang-format on
};

} // namespace fb::game::builtin

#endif // !FB_GAME_BUILTIN_CHARACTER_H