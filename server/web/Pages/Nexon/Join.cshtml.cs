using Dapper;
using Http.Model;
using Http.Service;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.RateLimiting;
using MySqlConnector;
using Web.Controllers;

namespace Web.Pages.Nexon
{
    [EnableRateLimiting(NexonController.RateLimit)]
    public class JoinModel : PageModel
    {
        public const int MinPasswordLength = 4;
        public const int MaxPasswordLength = 12;

        private readonly DbContext _dbContext;
        private readonly PasswordHasher<NexonAccount> _hasher;

        public JoinModel(DbContext dbContext, PasswordHasher<NexonAccount> hasher)
        {
            _dbContext = dbContext;
            _hasher = hasher;
        }

        [BindProperty]
        public string Name { get; set; }

        [BindProperty]
        public string Password { get; set; }

        [BindProperty]
        public string Confirmation { get; set; }

        public string Error { get; private set; }
        public bool Joined { get; private set; }

        public async Task OnPostAsync()
        {
            var account = new NexonAccount { Name = NexonAccount.Normalize(Name) };
            if (NexonAccount.ValidName(account.Name) == false)
            {
                Error = "ID는 영문 소문자와 숫자 4~12자로 입력하세요.";
                return;
            }

            if (Password == null || Password.Length is < MinPasswordLength or > MaxPasswordLength || Password.All(char.IsAsciiLetterOrDigit) == false)
            {
                Error = $"비밀번호는 영문과 숫자 {MinPasswordLength}~{MaxPasswordLength}자로 입력하세요.";
                return;
            }

            if (Password != Confirmation)
            {
                Error = "비밀번호 확인이 다릅니다.";
                return;
            }

            try
            {
                await using var conn = _dbContext.GetUnifiedConnection();
                await conn.ExecuteAsync(
                    "INSERT INTO `nexon_account` (`name`, `pw`) VALUES (@name, @pw)",
                    new { name = account.Name, pw = _hasher.HashPassword(account, Password) });
                Joined = true;
            }
            catch (MySqlException e) when (e.ErrorCode == MySqlErrorCode.DuplicateKeyEntry)
            {
                Error = "이미 있는 ID입니다.";
            }
        }
    }
}
