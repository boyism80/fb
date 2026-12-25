#ifndef __FB_GAME_SERVICE_STOCK_H__
#define __FB_GAME_SERVICE_STOCK_H__

#include <fb/model/datetime.h>
#include <fb/model/model.h>
#include <fb/synchronized.h>

#include <cstdint>
#include <map>
#include <optional>
#include <unordered_map>
#include <utility>
#include <vector>

namespace fb::game::service {

class stock
{
private:
    using shelf = std::pair<uint32_t, uint32_t>;

    struct sale
    {
        int64_t  period = 0;
        uint32_t sold   = 0;
    };

public:
    struct reserved_item
    {
        const fb::model::sell* sell   = nullptr;
        int64_t                period = 0;
        uint16_t               count  = 0;
    };

    using reservation = std::vector<reserved_item>;

private:
    fb::synchronized<std::map<shelf, sale>> _sales;

    static fb::model::timespan elapsed(const fb::model::datetime& now);
    static int64_t             period(const fb::model::sell& sell, const fb::model::datetime& now);
    static uint32_t            left(const std::map<shelf, sale>& sales, const fb::model::sell& sell, int64_t period);

public:
    std::optional<reservation> reserve(uint32_t pursuit, const std::unordered_map<uint32_t, uint16_t>& items, const fb::model::datetime& now);
    void                       release(const reservation& reserved);
    uint32_t                   left(const fb::model::sell& sell, const fb::model::datetime& now) const;
    fb::model::timespan        wait(const fb::model::sell& sell, const fb::model::datetime& now) const;
};

} // namespace fb::game::service

#endif
