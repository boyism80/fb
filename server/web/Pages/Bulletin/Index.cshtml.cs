using Fb.Model;
using Http.Service;

namespace Web.Pages.Bulletin
{
    public class IndexModel : BulletinPageModel
    {
        public IndexModel(RedisService redisService, IConfiguration configuration) : base(redisService, configuration)
        {
        }

        public IEnumerable<Fb.Model.Bulletin> Sections => Table.Bulletin.Values.OrderBy(x => x.Id);
    }
}
