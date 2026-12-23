using Http.Service;
using Microsoft.AspNetCore.Mvc;
using Web.Protection;

namespace Web.Pages.Bulletin
{
    public class ArticlesModel : BulletinPageModel
    {
        private readonly BulletinService _bulletinService;

        public ArticlesModel(BulletinService bulletinService, TicketStore tickets, IConfiguration configuration) : base(tickets, configuration)
        {
            _bulletinService = bulletinService;
        }

        [BindProperty(SupportsGet = true)]
        public ushort Offset { get; set; } = Fb.Model.ConstValue.Bulletin.MaxId;

        public List<Http.Model.Bulletin> Articles { get; private set; }
        public uint? Older { get; private set; }

        public async Task OnGetAsync()
        {
            Articles = await _bulletinService.GetArticleListAsync(Ticket.World, Section, Offset);
            if (Articles.Count > 0)
            {
                (Older, _) = await _bulletinService.GetAdjacentIdsAsync(Ticket.World, Section, Articles[^1].Id);
            }
        }

        public async Task<IActionResult> OnPostDeleteAsync(uint id)
        {
            var result = await _bulletinService.Delete(Ticket.World, Section, id, Ticket.User);
            Notice = Text(result switch
            {
                1 => "MESSAGE_BULLETIN_SUCCESS_DELETE",
                -1 or -2 => "MESSAGE_BULLETIN_ARTICLE_NOT_EXIST",
                -3 => "MESSAGE_BULLETIN_NOT_AUTH",
                _ => "MESSAGE_REQUEST_UNCONFIRMED"
            });
            return RedirectToPage("/Bulletin/Articles", new { Section });
        }
    }
}
