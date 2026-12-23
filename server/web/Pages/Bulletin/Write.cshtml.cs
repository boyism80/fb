using Fb.Model.EnumValue;
using Http;
using Http.Service;
using Microsoft.AspNetCore.Mvc;
using Web.Protection;
using Web.Services;

namespace Web.Pages.Bulletin
{
    public class WriteModel : BulletinPageModel
    {
        private readonly BulletinService _bulletinService;
        private readonly LogService _logService;

        public WriteModel(BulletinService bulletinService, LogService logService, TicketStore tickets, IConfiguration configuration) : base(tickets, configuration)
        {
            _bulletinService = bulletinService;
            _logService = logService;
        }

        [BindProperty]
        public string Title { get; set; }

        [BindProperty]
        public string Contents { get; set; }

        public string Error { get; private set; }

        public async Task<IActionResult> OnPostAsync()
        {
            var title = BlockedWordFilter.Filter(Title?.Trim() ?? string.Empty);
            var contents = BlockedWordFilter.Filter(Contents?.Replace("\r\n", "\n") ?? string.Empty);
            if (Writable == false)
            {
                Error = Text("MESSAGE_BULLETIN_NOT_AUTH");
            }
            else if (title.Length == 0)
            {
                Error = "제목을 입력하세요.";
            }
            else if (title.Length > Fb.Model.ConstValue.Bulletin.TitleLength)
            {
                Error = Text("MESSAGE_BULLETIN_TOO_LONG_TITLE");
            }
            else if (contents.Length > Fb.Model.ConstValue.Bulletin.ContentsLength)
            {
                Error = Text("MESSAGE_BULLETIN_TOO_LONG_CONTENTS");
            }
            else
            {
                Error = await SendAsync(title, contents);
            }

            if (Error != null)
            {
                return Page();
            }

            Notice = Text("MESSAGE_BULLETIN_WRITE");
            return RedirectToPage("/Bulletin/Articles", new { Section });
        }

        private async Task<string> SendAsync(string title, string contents)
        {
            try
            {
                if (await _bulletinService.Write(Ticket.World, Section, Ticket.User, Ticket.Role, title, contents) == false)
                {
                    return Text("MESSAGE_BULLETIN_WRITE_FAILED");
                }
            }
            catch (LogicException e) when (e.Error == ErrorCode.BulletinWriteCooldown)
            {
                return Text("MESSAGE_BULLETIN_WRITE_COOLDOWN");
            }

            await _logService.WriteAsync("bulletin_write", new
            {
                character_id = Ticket.User,
                section = Section,
                title
            });
            return null;
        }
    }
}
