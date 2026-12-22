using Http.Service;
using Microsoft.AspNetCore.Mvc;

namespace Web.Pages.Bulletin
{
    public class ArticleModel : BulletinPageModel
    {
        private readonly BulletinService _bulletinService;

        public ArticleModel(BulletinService bulletinService, RedisService redisService, IConfiguration configuration) : base(redisService, configuration)
        {
            _bulletinService = bulletinService;
        }

        [BindProperty(SupportsGet = true)]
        public uint Id { get; set; }

        public Http.Model.Bulletin Article { get; private set; }
        public uint? Older { get; private set; }
        public uint? Newer { get; private set; }

        public async Task<IActionResult> OnGetAsync()
        {
            (Article, _) = await _bulletinService.GetArticleAsync(Ticket.World, Section, Id);
            if (Article == null)
            {
                Notice = Text("MESSAGE_BULLETIN_ARTICLE_NOT_EXIST");
                return RedirectToPage("/Bulletin/Articles", new { Section });
            }

            (Older, Newer) = await _bulletinService.GetAdjacentIdsAsync(Ticket.World, Section, Id);
            return Page();
        }
    }
}
