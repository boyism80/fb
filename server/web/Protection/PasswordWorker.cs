using Http.Model;
using Microsoft.AspNetCore.Identity;

namespace Web.Protection
{
    public class PasswordWorker
    {
        private readonly PasswordHasher<NexonAccount> _hasher = new();
        private readonly SemaphoreSlim _slots = new(Math.Max(1, Environment.ProcessorCount / 2));

        public async Task<string> HashAsync(NexonAccount account, string password, CancellationToken cancellationToken)
        {
            await _slots.WaitAsync(cancellationToken);
            try
            {
                return _hasher.HashPassword(account, password);
            }
            finally
            {
                _slots.Release();
            }
        }

        public async Task<bool> VerifyAsync(NexonAccount account, string password, CancellationToken cancellationToken)
        {
            await _slots.WaitAsync(cancellationToken);
            try
            {
                return _hasher.VerifyHashedPassword(account, account.Pw, password) != PasswordVerificationResult.Failed;
            }
            finally
            {
                _slots.Release();
            }
        }
    }
}
