using Http.Model;
using Http.Service;

namespace Web.Services
{
    public record FoundProfile(Character Character, Option Option);

    public class ProfileFinder
    {
        private readonly DbContext _dbContext;

        public ProfileFinder(DbContext dbContext)
        {
            _dbContext = dbContext;
        }

        public async Task<FoundProfile> FindAsync(ProfileTicket viewer, string name)
        {
            var id = await _dbContext.Character.GetCharacterId(viewer.World, name);
            var character = id == null ? null : await _dbContext.Character.Get(viewer.World, id.Value);
            if (character == null)
            {
                return null;
            }

            var option = await _dbContext.Option.Get(viewer.World, character.Id) ?? new Option { Uid = character.Id };
            var hidden = character.Id != viewer.User && option.HiddenTo(character.Role, viewer.Role);
            return hidden ? null : new FoundProfile(character, option);
        }
    }
}
