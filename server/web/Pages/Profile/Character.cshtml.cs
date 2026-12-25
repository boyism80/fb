using Fb.Model;
using Fb.Model.EnumValue;
using Http.Extension;
using Http.Model;
using Http.Service;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Web.Characters;
using Web.Protection;
using Web.Services;
using Option = Http.Model.Option;

namespace Web.Pages.Profile
{
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public class CharacterModel : PageModel
    {
        private readonly DbContext _dbContext;
        private readonly RedisDistributedLockService _distributedLock;
        private readonly TicketStore _tickets;
        private readonly ProfileFinder _profiles;
        private readonly CharacterImages _images;
        private readonly string _locale;

        public CharacterModel(DbContext dbContext, RedisDistributedLockService distributedLock, TicketStore tickets, ProfileFinder profiles, CharacterImages images, IConfiguration configuration)
        {
            _dbContext = dbContext;
            _distributedLock = distributedLock;
            _tickets = tickets;
            _profiles = profiles;
            _images = images;
            _locale = configuration["Locale"] ?? "ko";
        }

        [BindProperty(SupportsGet = true)]
        public string Name { get; set; }

        public ProfileTicket Ticket { get; private set; }
        public Character Character { get; private set; }
        public bool Own => Character.Id == Ticket.User;
        public bool Visible { get; private set; }
        public bool Drawn => _images.IsAvailable;
        public string ClassName { get; private set; }
        public string ClanName { get; private set; }
        public string ClanRoleName { get; private set; }
        public string SpouseName { get; private set; }
        public int AchievementCount { get; private set; }

        public override async Task OnPageHandlerExecutionAsync(PageHandlerExecutingContext context, PageHandlerExecutionDelegate next)
        {
            Ticket = await _tickets.FindProfileAsync(HttpContext, Request.Cookies[ProfileTicket.Cookie]);
            if (Ticket == null)
            {
                context.Result = Page();
            }
            else if (await _tickets.TakeProfileAsync(HttpContext, Ticket) == false)
            {
                context.Result = StatusCode(StatusCodes.Status429TooManyRequests);
            }
            else
            {
                await next();
            }
        }

        public async Task OnGetAsync()
        {
            var found = await _profiles.FindAsync(Ticket, Name);
            if (found == null)
            {
                return;
            }

            var world = Ticket.World;
            var character = found.Character;
            Character = character;
            Visible = found.Option.Profile;
            ClassName = FormatClass(character);
            AchievementCount = (await _dbContext.Achievement.Get(world, character.Id)).Count();
            if (Visible || Own)
            {
                await LoadClanAsync(world, character.Id);
                await LoadSpouseAsync(world, character.Id);
            }
        }

        public async Task<IActionResult> OnPostAsync(bool visible)
        {
            await using (await _distributedLock.Lock(Ticket.World, Option.DistributedLockKey(Ticket.User)))
            {
                var option = await _dbContext.Option.Get(Ticket.World, Ticket.User);
                if (option != null)
                {
                    option.Profile = visible;
                    _dbContext.Option.Set(Ticket.World, option);
                    await _dbContext.SaveChangesAsync();
                }
            }

            return RedirectToPage(new { Name });
        }

        private async Task LoadClanAsync(uint world, uint user)
        {
            var clan = (await _dbContext.CharacterRealtimeState.Get(world, user))?.Clan;
            var member = clan == null ? null : await _dbContext.ClanMember.Get(world, clan.Value, user);
            if (member == null)
            {
                return;
            }

            ClanName = (await _dbContext.Clan.Get(world, clan.Value))?.Name;
            ClanRoleName = ((ClanRole)member.Role switch
            {
                ClanRole.Master => "MESSAGE_CLAN_ROLE_MASTER",
                ClanRole.Deputy => "MESSAGE_CLAN_ROLE_DEPUTY",
                ClanRole.Officer => "MESSAGE_CLAN_ROLE_OFFICER",
                _ => "MESSAGE_CLAN_ROLE_MATE"
            }).ToText(_locale);
        }

        private async Task LoadSpouseAsync(uint world, uint user)
        {
            var spouse = (await _dbContext.Marriage.Get(world, user))?.SpouseId;
            if (spouse != null && (await _dbContext.Marriage.Get(world, spouse.Value))?.SpouseId == user)
            {
                SpouseName = await _dbContext.Character.GetName(world, spouse.Value);
            }
        }

        private string FormatClass(Character character)
        {
            var promotions = Table.Promotion[(Class)character.Class];
            var name = promotions[character.Promotion].Name.ToText(_locale);
            return character.Promotion == 0 ? name : $"{name} ({promotions[0].Name.ToText(_locale)} {character.Promotion}차)";
        }
    }
}
