using Http.Model;
using Http.Service;
using Microsoft.Extensions.Options;
using Newtonsoft.Json;
using StackExchange.Redis;

namespace Web.Protection
{
    public class TicketStore
    {
        private const string FindBoundScript = """
            local ticket = redis.call('GET', KEYS[1])
            if ticket == false then
                return false
            end

            local owner = redis.call('GET', KEYS[2])
            if owner == false then
                redis.call('SET', KEYS[2], ARGV[1], 'PX', redis.call('PTTL', KEYS[1]))
            elseif owner ~= ARGV[1] then
                return false
            end
            return ticket
            """;

        private readonly RedisService _redisService;
        private readonly SessionService _sessionService;
        private readonly RequestQuota _quota;
        private readonly RejectionLog _rejections;
        private readonly ProtectionOptions _options;

        public TicketStore(RedisService redisService, SessionService sessionService, RequestQuota quota, RejectionLog rejections, IOptions<ProtectionOptions> options)
        {
            _redisService = redisService;
            _sessionService = sessionService;
            _quota = quota;
            _rejections = rejections;
            _options = options.Value;
        }

        public async Task<BulletinTicket> FindBulletinAsync(HttpContext context, string id)
        {
            var client = ClientAddress.Of(context);
            var value = RedisValue.Null;
            if (WebTicket.Valid(id))
            {
                var key = BulletinTicket.RedisKey(id);
                value = (RedisValue)await _redisService.GetUnifiedConnection().EvalAsync(FindBoundScript, [key, $"{key}:client"], [client]);
            }

            if (value.IsNull)
            {
                _rejections.Add("ticket", client);
                return null;
            }

            var ticket = JsonConvert.DeserializeObject<BulletinTicket>(value);
            var session = await _sessionService.Get(ticket.World, ticket.Name);
            return session?.Uid == ticket.User ? ticket : null;
        }

        public async Task<bool> TakeBulletinAsync(HttpContext context, BulletinTicket ticket)
        {
            var allowed = await _quota.TakeAsync($"bulletin:{ticket.World}:{ticket.User}", _options.BoardRequestsPerMinute, TimeSpan.FromMinutes(1));
            if (allowed == false)
            {
                _rejections.Add("bulletin", ClientAddress.Of(context));
            }

            return allowed;
        }

        public async Task<NexonTicket> FindNexonAsync(HttpContext context, string id)
        {
            var value = RedisValue.Null;
            if (WebTicket.Valid(id))
            {
                value = await _redisService.GetUnifiedConnection().Connection.StringGetAsync(NexonTicket.RedisKey(id));
            }

            if (value.IsNull)
            {
                _rejections.Add("ticket", ClientAddress.Of(context));
                return null;
            }

            return JsonConvert.DeserializeObject<NexonTicket>(value);
        }
    }
}
