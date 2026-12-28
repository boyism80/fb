#include <fb/game/handler/timer/hired_merchant_timer.h>

using namespace fb::game::handler::timer;

hired_merchant_timer::hired_merchant_timer(fb::game::server& server) :
    fb::handler::timer<fb::game::server>(server)
{ }

async::task<void> hired_merchant_timer::handle()
{
    co_await this->server.hired_merchants.refresh();
}
