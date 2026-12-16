#ifndef __FB_BOT_CREW_HOARD_H__
#define __FB_BOT_CREW_HOARD_H__

#include <cstdint>
#include <map>
#include <mutex>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

namespace fb::bot::crew {

class hoard
{
public:
    struct report
    {
        uint32_t              oid   = 0;
        uint16_t              x     = 0;
        uint16_t              y     = 0;
        int64_t               price = 0;
        int64_t               worth = 0;
        std::vector<uint32_t> oids;
    };

    struct pile
    {
        uint32_t              oid   = 0;
        uint16_t              x     = 0;
        uint16_t              y     = 0;
        int64_t               price = 0;
        int64_t               worth = 0;
        int64_t               since = 0;
        std::vector<uint32_t> oids;
    };

    struct watch
    {
        std::string           name;
        uint16_t              x       = 0;
        uint16_t              y       = 0;
        uint16_t              reach_x = 0;
        uint16_t              reach_y = 0;
        std::vector<report>   found;
        std::vector<uint32_t> tiles;
    };

private:
    using seat = std::pair<std::string, uint16_t>;

    struct row
    {
        pile                                         shown;
        std::map<std::string, std::vector<uint32_t>> takers;
        std::unordered_set<std::string>              declined;
    };

    struct den
    {
        std::unordered_set<uint32_t>      present;
        std::unordered_map<uint32_t, row> rows;
    };

private:
    inline static std::mutex                         _mutex;
    inline static std::map<seat, den>                _dens;
    inline static std::unordered_map<uint32_t, seat> _seats;

private:
    static den* find(uint32_t id);
    static void vacate(uint32_t id);

public:
    static uint32_t          tile(uint16_t x, uint16_t y);
    static std::vector<pile> attend(uint32_t id, std::vector<std::string> crew, uint16_t map, int64_t now, int64_t ground, const watch& seen);
    static void              leave(uint32_t id);
    static void              picked(uint32_t id, uint32_t oid);
};

} // namespace fb::bot::crew

#endif
