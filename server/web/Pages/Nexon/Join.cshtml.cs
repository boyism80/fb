using Dapper;
using Http.Model;
using Http.Service;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Extensions.Options;
using MySqlConnector;
using Web.Protection;

namespace Web.Pages.Nexon
{
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public class JoinModel : PageModel
    {
        private const string LimitedError = "가입 시도가 너무 많습니다. 나중에 다시 하세요.";

        private readonly DbContext _dbContext;
        private readonly TicketStore _tickets;
        private readonly RequestQuota _quota;
        private readonly PasswordWorker _passwords;
        private readonly ProtectionOptions _options;

        public JoinModel(DbContext dbContext, TicketStore tickets, RequestQuota quota, PasswordWorker passwords, IOptions<ProtectionOptions> options)
        {
            _dbContext = dbContext;
            _tickets = tickets;
            _quota = quota;
            _passwords = passwords;
            _options = options.Value;
        }

        [BindProperty(SupportsGet = true)]
        public string Ticket { get; set; }

        [BindProperty]
        public string Name { get; set; }

        [BindProperty]
        public string Password { get; set; }

        [BindProperty]
        public string Confirmation { get; set; }

        public string Error { get; private set; }
        public bool Joined { get; private set; }
        public bool Admitted { get; private set; }

        public override async Task OnPageHandlerExecutionAsync(PageHandlerExecutingContext context, PageHandlerExecutionDelegate next)
        {
            Admitted = await _tickets.FindNexonAsync(HttpContext, Ticket) != null;
            if (Admitted)
            {
                await next();
            }
            else
            {
                Response.StatusCode = StatusCodes.Status403Forbidden;
                context.Result = Page();
            }
        }

        public async Task OnPostAsync()
        {
            var account = new NexonAccount { Name = NexonAccount.Normalize(Name) };
            if (NexonAccount.ValidName(account.Name) == false)
            {
                Error = "ID는 영문 소문자와 숫자 4~12자로 입력하세요.";
                return;
            }

            if (NexonAccount.ValidPassword(Password) == false)
            {
                Error = $"비밀번호는 영문과 숫자 {NexonAccount.MinPasswordLength}~{NexonAccount.MaxPasswordLength}자로 입력하세요.";
                return;
            }

            if (Password != Confirmation)
            {
                Error = "비밀번호 확인이 다릅니다.";
                return;
            }

            if (await _quota.TakeAsync($"join:attempt:{Ticket}", _options.JoinAttemptsPerTicket, NexonTicket.Ttl) == false)
            {
                Error = LimitedError;
                return;
            }

            await using var conn = _dbContext.GetUnifiedConnection();
            if (await conn.ExecuteScalarAsync<bool>("SELECT EXISTS(SELECT 1 FROM `nexon_account` WHERE `name` = @name)", new { name = account.Name }))
            {
                Error = "이미 있는 ID입니다.";
                return;
            }

            if (await _quota.TakeAsync($"join:ticket:{Ticket}", _options.JoinsPerTicket, NexonTicket.Ttl) == false ||
                await _quota.TakeAsync($"join:client:{ClientAddress.Of(HttpContext)}", _options.JoinsPerClientPerDay, TimeSpan.FromDays(1)) == false)
            {
                Error = LimitedError;
                return;
            }

            try
            {
                await conn.ExecuteAsync(
                    "INSERT INTO `nexon_account` (`name`, `pw`) VALUES (@name, @pw)",
                    new { name = account.Name, pw = await _passwords.HashAsync(account, Password, HttpContext.RequestAborted) });
                Joined = true;
            }
            catch (MySqlException e) when (e.ErrorCode == MySqlErrorCode.DuplicateKeyEntry)
            {
                Error = "이미 있는 ID입니다.";
            }
        }
    }
}
