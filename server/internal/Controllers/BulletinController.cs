using AutoMapper;
using fb.protocol.@internal;
using Fb.Model.EnumValue;
using Http;
using Http.Model;
using Http.Service;
using Microsoft.AspNetCore.Mvc;
using Newtonsoft.Json;
using System.Security.Cryptography;
using Request = fb.protocol.@internal.request;
using Response = fb.protocol.@internal.response;

namespace Internal.Controllers
{
    [ApiController]
    [Route("bulletin")]
    public class BulletinController : ControllerBase
    {
        private readonly IConfiguration _configuration;
        private readonly IMapper _mapper;
        private readonly DbContext _dbContext;
        private readonly BulletinService _bulletinService;
        private readonly RedisService _redisService;
        private readonly ILogger<BulletinController> _logger;

        public BulletinController(
            IConfiguration configuration,
            IMapper mapper,
            DbContext dbContext,
            BulletinService bulletinService,
            RedisService redisService,
            ILogger<BulletinController> logger)
        {
            _configuration = configuration;
            _mapper = mapper;
            _dbContext = dbContext;
            _bulletinService = bulletinService;
            _redisService = redisService;
            _logger = logger;
        }

        [HttpGet("{world}/{section}")]
        public async Task<Response.GetArticleList> GetArticleList(uint world, uint section, [FromQuery(Name = "offset")] ushort offset)
        {
            var articleList = await _bulletinService.GetArticleListAsync(world, section, offset);

            var summaryList = _mapper.Map<List<Http.Model.Bulletin>, List<ArticleSummary>>(articleList);
            return new Response.GetArticleList
            {
                SummaryList = summaryList
            };
        }

        [HttpGet("{world}/{section}/{id}")]
        public async Task<Response.GetArticle> GetArticle(uint world, uint section, ushort id)
        {
            try
            {
                var (article, next) = await _bulletinService.GetArticleAsync(world, section, id);

                if (article == null)
                {
                    throw new LogicException(Fb.Model.EnumValue.ErrorCode.ArticleNotExists);
                }

                return new Response.GetArticle
                {
                    Article = _mapper.Map<fb.protocol.@internal.Article>(article),
                    Next = next,
                    Success = true,
                };
            }
            catch (Exception)
            {
                return new Response.GetArticle
                {
                    Success = false
                };
            }
        }

        [HttpPost("ticket")]
        public async Task<Response.IssueBulletinTicket> IssueTicket(Request.IssueBulletinTicket request)
        {
            var ticket = Convert.ToHexString(RandomNumberGenerator.GetBytes(BulletinTicket.KeySize));
            var value = JsonConvert.SerializeObject(new BulletinTicket
            {
                World = request.World,
                User = request.User,
                Role = (Role)request.Role,
                Sections = request.Sections,
                UiMode = (ClientUiMode)request.UiMode
            });
            await _redisService.GetUnifiedConnection().Connection.StringSetAsync(BulletinTicket.RedisKey(ticket), value, BulletinTicket.Ttl);
            return new Response.IssueBulletinTicket
            {
                Ticket = ticket
            };
        }

        [HttpPost("write")]
        public async Task<Response.WriteArticle> Write(Request.WriteArticle request)
        {
            try
            {
                var success = await _bulletinService.Write(
                    request.World,
                    request.Section,
                    request.User,
                    (Role)request.Role,
                    request.Title,
                    request.Contents
                );

                return new Response.WriteArticle
                {
                    Error = (uint)(success ? ErrorCode.None : ErrorCode.Unhandled)
                };
            }
            catch (LogicException e)
            {
                return new Response.WriteArticle
                {
                    Error = (uint)e.Error
                };
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error enqueueing bulletin write");
                return new Response.WriteArticle
                {
                    Error = (uint)ErrorCode.Unhandled
                };
            }
        }

        [HttpPost("delete")]
        public async Task<Response.DeleteArticle> Delete(Request.DeleteArticle request)
        {
            try
            {
                var result = await _bulletinService.Delete(
                    request.World,
                    request.Section,
                    request.Id,
                    request.User
                );

                return new Response.DeleteArticle
                {
                    Result = result
                };
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error enqueueing bulletin delete");
                return new Response.DeleteArticle
                {
                    Result = -4
                };
            }
        }
    }
}