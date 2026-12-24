using Microsoft.AspNetCore.Mvc;
using Web.Maps;

namespace Web.Controllers
{
    [Route("map/{id:int:min(0)}")]
    public class MapController : Controller
    {
        private const int CacheSeconds = 3600;

        private readonly MapImages _images;

        public MapController(MapImages images)
        {
            _images = images;
        }

        [HttpGet("plan.png")]
        [ResponseCache(Duration = CacheSeconds)]
        public async Task<IActionResult> DrawPlanAsync(uint id)
        {
            return Show(await _images.DrawPlanAsync(id, HttpContext.RequestAborted));
        }

        [HttpGet("art.png")]
        [ResponseCache(Duration = CacheSeconds)]
        public async Task<IActionResult> DrawArtAsync(uint id)
        {
            return Show(await _images.DrawArtAsync(id, HttpContext.RequestAborted));
        }

        private IActionResult Show(byte[] image)
        {
            return image == null ? NotFound() : File(image, "image/png");
        }
    }
}
