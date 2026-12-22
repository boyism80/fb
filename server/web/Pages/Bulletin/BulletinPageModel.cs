using Fb.Model;
using Http.Extension;
using Http.Model;
using Http.Service;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Newtonsoft.Json;

namespace Web.Pages.Bulletin
{
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public abstract class BulletinPageModel : PageModel
    {
        public const string SkinCookie = "skin";
        private const string TicketCookie = "boardinfo";

        private readonly RedisService _redisService;
        private readonly string _locale;

        protected BulletinPageModel(RedisService redisService, IConfiguration configuration)
        {
            _redisService = redisService;
            _locale = configuration["Locale"] ?? "ko";
        }

        [BindProperty(SupportsGet = true)]
        public uint Section { get; set; }

        [TempData]
        public string Notice { get; set; }

        public BulletinTicket Ticket { get; private set; }

        public string SectionName => Table.Bulletin[Section].Name.ToText(_locale);

        public bool Writable => Ticket.Sections.Contains(Section);

        public string Text(string key)
        {
            return key.ToText(_locale);
        }

        public override async Task OnPageHandlerExecutionAsync(PageHandlerExecutingContext context, PageHandlerExecutionDelegate next)
        {
            var cookie = Request.Cookies[TicketCookie];
            if (string.IsNullOrEmpty(cookie) == false)
            {
                var value = await _redisService.GetUnifiedConnection().Connection.StringGetAsync(BulletinTicket.RedisKey(cookie));
                if (value.HasValue)
                {
                    Ticket = JsonConvert.DeserializeObject<BulletinTicket>(value);
                }
            }

            if (Ticket == null)
            {
                context.Result = RedirectToPage("/Bulletin/Expired");
            }
            else if (Table.Bulletin.ContainsKey(Section) == false)
            {
                context.Result = NotFound();
            }
            else
            {
                Response.Cookies.Append(SkinCookie, Ticket.UiMode.ToString());
                ViewData[SkinCookie] = Ticket.UiMode.ToString();
                await next();
            }
        }
    }
}
