using Http.Model;
using Http.Service;
using Microsoft.AspNetCore.Mvc;
using Web.Characters;
using Web.Protection;
using Web.Services;

namespace Web.Controllers
{
    [Route("profile/{name}")]
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public class ProfileController : Controller
    {
        private readonly DbContext _dbContext;
        private readonly TicketStore _tickets;
        private readonly ProfileFinder _profiles;
        private readonly CharacterImages _images;

        public ProfileController(DbContext dbContext, TicketStore tickets, ProfileFinder profiles, CharacterImages images)
        {
            _dbContext = dbContext;
            _tickets = tickets;
            _profiles = profiles;
            _images = images;
        }

        [HttpGet("look.png")]
        public async Task<IActionResult> DrawLookAsync(string name)
        {
            var ticket = await _tickets.FindProfileAsync(HttpContext, Request.Cookies[ProfileTicket.Cookie]);
            if (ticket == null)
            {
                return NotFound();
            }

            if (await _tickets.TakeLookAsync(HttpContext, ticket) == false)
            {
                return StatusCode(StatusCodes.Status429TooManyRequests);
            }

            var found = await _profiles.FindAsync(ticket, name);
            if (found == null)
            {
                return NotFound();
            }

            var items = await _dbContext.Item.Get(ticket.World, found.Character.Id);
            var equipped = items.Where(item => item.Stored == -1 && item.Parts != 0).ToList();
            var image = _images.Draw(CharacterLook.From(found.Character, equipped, found.Option.VisibleHelmet), ticket.UiMode);
            return image == null ? NotFound() : File(image, "image/png");
        }
    }
}
