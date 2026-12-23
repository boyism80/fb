using Dapper;
using Http.Model;
using Http.Service;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;
using Web.Protection;

namespace Web.Controllers
{
    [Route("nexon")]
    public class NexonController : Controller
    {
        private const string Confirmed = "1";
        private const string UnknownId = "0, ID";
        private const string WrongPassword = "0 PW";
        private const string Refused = "0, NO";
        private static readonly TimeSpan ClientWindow = TimeSpan.FromMinutes(10);
        private static readonly TimeSpan AccountWindow = TimeSpan.FromHours(1);

        private readonly DbContext _dbContext;
        private readonly RedisService _redisService;
        private readonly TicketStore _tickets;
        private readonly RequestQuota _quota;
        private readonly PasswordWorker _passwords;
        private readonly ProtectionOptions _options;

        public NexonController(DbContext dbContext, RedisService redisService, TicketStore tickets, RequestQuota quota, PasswordWorker passwords, IOptions<ProtectionOptions> options)
        {
            _dbContext = dbContext;
            _redisService = redisService;
            _tickets = tickets;
            _quota = quota;
            _passwords = passwords;
            _options = options.Value;
        }

        [HttpPost("check")]
        public async Task<ContentResult> Check([FromForm] string ticket, [FromForm] string id, [FromForm] string pw)
        {
            var owner = await _tickets.FindNexonAsync(HttpContext, ticket);
            if (owner == null || await _quota.TakeAsync($"check:ticket:{ticket}", _options.ChecksPerTicket, NexonTicket.Ttl) == false)
            {
                return Content(Refused, "text/plain");
            }

            var name = NexonAccount.Normalize(id);
            if (NexonAccount.ValidName(name) == false)
            {
                return Content(UnknownId, "text/plain");
            }

            await using var conn = _dbContext.GetUnifiedConnection();
            var account = await conn.QuerySingleOrDefaultAsync<NexonAccount>(
                "SELECT `id`, `name`, `pw` FROM `nexon_account` WHERE `name` = @name",
                new { name });
            if (account == null)
            {
                return Content(UnknownId, "text/plain");
            }

            var clientKey = $"check:client:{account.Id}:{ClientAddress.Of(HttpContext)}";
            if (await _quota.TakeAsync(clientKey, _options.CheckFailuresPerClient, ClientWindow) == false ||
                await _quota.TakeAsync($"check:account:{account.Id}", _options.CheckFailuresPerAccount, AccountWindow) == false)
            {
                return Content(Refused, "text/plain");
            }

            if (NexonAccount.ValidPassword(pw) == false || await _passwords.VerifyAsync(account, pw, HttpContext.RequestAborted) == false)
            {
                return Content(WrongPassword, "text/plain");
            }

            await _quota.ResetAsync(clientKey);
            var key = NexonAccount.ConfirmationKey(name, owner.User);
            await _redisService.GetUnifiedConnection().Connection.StringSetAsync(key, account.Id, NexonAccount.ConfirmationTtl);
            return Content(Confirmed, "text/plain");
        }
    }
}
