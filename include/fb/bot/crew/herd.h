#ifndef __FB_BOT_CREW_HERD_H__
#define __FB_BOT_CREW_HERD_H__

#include <cstdint>
#include <map>
#include <mutex>
#include <optional>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

namespace fb::model {
class mob;
}

namespace fb::bot::crew {

class herd
{
public:
    struct hex
    {
        bool    laid = false;
        int64_t at   = 0;
        int64_t ends = 0;
    };

    struct chant
    {
        int64_t                at = 0;
        std::optional<int64_t> before;
    };

    struct sighting
    {
        uint32_t               oid  = 0;
        uint32_t               kind = 0;
        uint16_t               x    = 0;
        uint16_t               y    = 0;
        std::optional<int>     face;
        int64_t                hp     = 0;
        int64_t                max_hp = 0;
        int64_t                damage = 0;
        int64_t                speed  = 0;
        const fb::model::mob*  model  = nullptr;
        int64_t                shown  = 0;
        std::optional<int64_t> acted;
        std::map<int, int64_t> effects;
        std::map<int, int64_t> chants;
    };

    struct mob
    {
        sighting                     seen;
        int64_t                      acted  = 0;
        int64_t                      period = 0;
        int64_t                      lag    = 0;
        std::map<std::string, hex>   hexes;
        std::map<int, chant>         chants;
        std::map<uint32_t, int64_t>  dealt;
        std::unordered_set<uint32_t> watchers;
    };

    struct lateness
    {
        int64_t total = 0;
        int64_t count = 0;
    };

    struct loss
    {
        uint32_t oid  = 0;
        uint32_t kind = 0;
        int64_t  at   = 0;
    };

    struct litter
    {
        uint16_t    x     = 0;
        uint16_t    y     = 0;
        uint16_t    look  = 0;
        uint8_t     color = 0;
        std::string name;
    };

    struct view
    {
        std::vector<mob>      watched;
        std::vector<uint32_t> unseen;
        std::vector<loss>     fallen;
    };

private:
    using seat = std::pair<std::string, uint16_t>;

    struct pen
    {
        std::unordered_map<uint32_t, size_t>  present;
        std::unordered_map<uint32_t, mob>     mobs;
        std::vector<loss>                     fallen;
        std::unordered_map<uint32_t, int64_t> buried;
        std::unordered_map<uint32_t, litter>  litters;
    };

private:
    inline static std::mutex                             _mutex;
    inline static std::map<seat, pen>                    _pens;
    inline static std::unordered_map<uint32_t, seat>     _seats;
    inline static std::unordered_map<uint32_t, int64_t>  _cadence;
    inline static std::unordered_map<uint32_t, lateness> _lateness;

private:
    static pen* find(uint32_t id);
    static bool buried(const pen& here, uint32_t oid, int64_t shown);
    static void vacate(uint32_t id);

public:
    static view        attend(uint32_t id, std::vector<std::string> crew, uint16_t map, int64_t now, int64_t stale, const std::vector<sighting>& sights);
    static void        leave(uint32_t id);
    static void        casting(uint32_t id, uint32_t oid, const std::string& spell, int64_t at);
    static void        laid(uint32_t id, uint32_t oid, const std::string& spell, int64_t ends);
    static void        dealt(uint32_t id, uint32_t by, const std::unordered_map<uint32_t, int64_t>& amounts);
    static void        felled(uint32_t id, uint32_t oid, int64_t shown, int64_t at);
    static void        littered(uint32_t id, uint32_t oid, litter item);
    static std::string litter_name(uint32_t id, uint32_t oid, uint16_t x, uint16_t y, uint16_t look, uint8_t color);
};

} // namespace fb::bot::crew

#endif
