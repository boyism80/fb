using Fb.Model.EnumValue;
using Http.Model;
using Http.Service;
using Microsoft.AspNetCore.Mvc;
using Newtonsoft.Json;
using Request = fb.protocol.@internal.request;
using Response = fb.protocol.@internal.response;

namespace Internal.Controllers
{
    [ApiController]
    [Route("profile")]
    public class ProfileController : ControllerBase
    {
        private readonly DbContext _dbContext;
        private readonly RedisService _redisService;

        public ProfileController(DbContext dbContext, RedisService redisService)
        {
            _dbContext = dbContext;
            _redisService = redisService;
        }

        [HttpPost("ticket")]
        public async Task<Response.IssueProfileTicket> IssueTicket(Request.IssueProfileTicket request)
        {
            var ticket = WebTicket.Create();
            var value = JsonConvert.SerializeObject(new ProfileTicket
            {
                World = request.World,
                User = request.User,
                Name = await _dbContext.Character.GetName(request.World, request.User),
                Role = (Role)request.Role,
                UiMode = (ClientUiMode)request.UiMode
            });
            await _redisService.GetUnifiedConnection().Connection.StringSetAsync(ProfileTicket.RedisKey(ticket), value, CharacterTicket.Ttl);
            return new Response.IssueProfileTicket
            {
                Ticket = ticket
            };
        }
    }
}
