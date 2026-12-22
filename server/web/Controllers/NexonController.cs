using Dapper;
using Http.Model;
using Http.Service;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using System.Net;

namespace Web.Controllers
{
    [Route("nexon")]
    public class NexonController : Controller
    {
        public const string RateLimit = "nexon";
        private const string Confirmed = "1";
        private const string UnknownId = "0, ID";
        private const string WrongPassword = "0 PW";

        private readonly DbContext _dbContext;
        private readonly RedisService _redisService;
        private readonly PasswordHasher<NexonAccount> _hasher;

        public NexonController(DbContext dbContext, RedisService redisService, PasswordHasher<NexonAccount> hasher)
        {
            _dbContext = dbContext;
            _redisService = redisService;
            _hasher = hasher;
        }

        public static string ClientIp(HttpContext context)
        {
            var address = context.Connection.RemoteIpAddress ?? IPAddress.None;
            if (IPAddress.IsLoopback(address))
            {
                address = IPAddress.Loopback;
            }

            return (address.IsIPv4MappedToIPv6 ? address.MapToIPv4() : address).ToString();
        }

        [HttpGet("check")]
        [EnableRateLimiting(RateLimit)]
        public async Task<ContentResult> Check(string id, string pw)
        {
            var name = NexonAccount.Normalize(id);
            await using var conn = _dbContext.GetUnifiedConnection();
            var account = await conn.QuerySingleOrDefaultAsync<NexonAccount>(
                "SELECT `id`, `name`, `pw` FROM `nexon_account` WHERE `name` = @name",
                new { name });
            if (account == null)
            {
                return Content(UnknownId, "text/plain");
            }

            if (_hasher.VerifyHashedPassword(account, account.Pw, pw ?? string.Empty) == PasswordVerificationResult.Failed)
            {
                return Content(WrongPassword, "text/plain");
            }

            var key = NexonAccount.ConfirmationKey(name, ClientIp(HttpContext));
            await _redisService.GetUnifiedConnection().Connection.StringSetAsync(key, account.Id, NexonAccount.ConfirmationTtl);
            return Content(Confirmed, "text/plain");
        }
    }
}
