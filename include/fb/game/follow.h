#ifndef __GAME_FOLLOW_H__
#define __GAME_FOLLOW_H__

#include <cstdint>
#include <string>

namespace fb::game {

enum class FOLLOW_TYPE : uint8_t
{
    APPEAR   = 0x00,
    SUMMON   = 0x01,
    SPECTATE = 0x02,
    RETURN   = 0x03,
};

struct transfer_follow
{
    FOLLOW_TYPE type = FOLLOW_TYPE::RETURN;
    std::string name;
};

} // namespace fb::game

#endif
