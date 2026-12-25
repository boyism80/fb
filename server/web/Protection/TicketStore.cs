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

        public Task<BulletinTicket> FindBulletinAsync(HttpContext context, string id)
        {
            return FindBoundAsync<BulletinTicket>(context, id, BulletinTicket.RedisKey(id));
        }

        public Task<ProfileTicket> FindProfileAsync(HttpContext context, string id)
        {
            return FindBoundAsync<ProfileTicket>(context, id, ProfileTicket.RedisKey(id));
        }

        private async Task<T> FindBoundAsync<T>(HttpContext context, string id, string key) where T : CharacterTicket
        {
            var client = ClientAddress.Of(context);
            var value = RedisValue.Null;
            if (WebTicket.Valid(id))
            {
                value = (RedisValue)await _redisService.GetUnifiedConnection().EvalAsync(FindBoundScript, [key, $"{key}:client"], [client]);
            }

            if (value.IsNull)
            {
                _rejections.Add("ticket", client);
                return null;
            }

            var ticket = JsonConvert.DeserializeObject<T>(value);
            var session = await _sessionService.Get(ticket.World, ticket.Name);
            return session?.Uid == ticket.User ? ticket : null;
        }

        public Task<bool> TakeBulletinAsync(HttpContext context, BulletinTicket ticket)
        {
            return TakeAsync(context, "bulletin", ticket, _options.BoardRequestsPerMinute);
        }

        public Task<bool> TakeProfileAsync(HttpContext context, ProfileTicket ticket)
        {
            return TakeAsync(context, "profile", ticket, _options.ProfileRequestsPerMinute);
        }

        public Task<bool> TakeLookAsync(HttpContext context, ProfileTicket ticket)
        {
            return TakeAsync(context, "look", ticket, _options.ProfileRequestsPerMinute);
        }

        private async Task<bool> TakeAsync(HttpContext context, string kind, CharacterTicket ticket, int limit)
        {
            var allowed = await _quota.TakeAsync($"{kind}:{ticket.World}:{ticket.User}", limit, TimeSpan.FromMinutes(1));
            if (allowed == false)
            {
                _rejections.Add(kind, ClientAddress.Of(context));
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
