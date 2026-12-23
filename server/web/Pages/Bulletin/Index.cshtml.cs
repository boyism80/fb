using Fb.Model;
using Web.Protection;

namespace Web.Pages.Bulletin
{
    public class IndexModel : BulletinPageModel
    {
        public IndexModel(TicketStore tickets, IConfiguration configuration) : base(tickets, configuration)
        {
        }

        public IEnumerable<Fb.Model.Bulletin> Sections => Table.Bulletin.Values.OrderBy(x => x.Id);
    }
}
