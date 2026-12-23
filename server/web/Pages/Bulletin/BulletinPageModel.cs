using Fb.Model;
using Http.Extension;
using Http.Model;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Web.Protection;

namespace Web.Pages.Bulletin
{
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public abstract class BulletinPageModel : PageModel
    {
        public const string SkinCookie = "skin";
        private const string TicketCookie = "boardinfo";

        private readonly TicketStore _tickets;
        private readonly string _locale;

        protected BulletinPageModel(TicketStore tickets, IConfiguration configuration)
        {
            _tickets = tickets;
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
            Ticket = await _tickets.FindBulletinAsync(HttpContext, Request.Cookies[TicketCookie]);
            if (Ticket == null)
            {
                context.Result = RedirectToPage("/Bulletin/Expired");
            }
            else if (await _tickets.TakeBulletinAsync(HttpContext, Ticket) == false)
            {
                context.Result = StatusCode(StatusCodes.Status429TooManyRequests);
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
