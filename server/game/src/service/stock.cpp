#include <fb/game/service/stock.h>

#include <chrono>

using namespace fb::game::service;

fb::model::timespan stock::elapsed(const fb::model::datetime& now)
{
    return now - fb::model::datetime("1970-01-01 00:00:00");
}

int64_t stock::period(const fb::model::sell& sell, const fb::model::datetime& now)
{
    return elapsed(now).total_microseconds() / sell.restock.value().total_microseconds();
}

uint32_t stock::left(const std::map<shelf, sale>& sales, const fb::model::sell& sell, int64_t period)
{
    auto limit = sell.stock.value();
    auto it    = sales.find({sell.parent, sell.item});
    if (it == sales.end() || it->second.period != period)
        return limit;

    return limit - it->second.sold;
}

std::optional<stock::reservation> stock::reserve(uint32_t pursuit, const std::unordered_map<uint32_t, uint16_t>& items, const fb::model::datetime& now)
{
    auto  reserved = reservation();
    auto  guard    = this->_sales.enter_write();
    auto& sales    = guard.value();
    for (auto& [item, count] : items)
    {
        auto sell = fb::model::table::sell->find(pursuit, fb::model::table::item[item]);
        if (sell == nullptr || sell->limited() == false)
            continue;

        auto period = stock::period(*sell, now);
        if (stock::left(sales, *sell, period) < count)
            return std::nullopt;

        reserved.push_back({sell, period, count});
    }

    for (auto& [sell, period, count] : reserved)
    {
        auto& entry = sales[{sell->parent, sell->item}];
        if (entry.period != period)
            entry = {period, 0};

        entry.sold += count;
    }

    return reserved;
}

void stock::release(const reservation& reserved)
{
    auto  guard = this->_sales.enter_write();
    auto& sales = guard.value();
    for (auto& [sell, period, count] : reserved)
    {
        auto& entry = sales[{sell->parent, sell->item}];
        if (entry.period == period)
            entry.sold -= count;
    }
}

uint32_t stock::left(const fb::model::sell& sell, const fb::model::datetime& now) const
{
    auto guard = this->_sales.enter_read();
    return stock::left(guard.value(), sell, stock::period(sell, now));
}

fb::model::timespan stock::wait(const fb::model::sell& sell, const fb::model::datetime& now) const
{
    auto restock = sell.restock.value().total_microseconds();
    return fb::model::timespan(std::chrono::microseconds(restock - elapsed(now).total_microseconds() % restock));
}
