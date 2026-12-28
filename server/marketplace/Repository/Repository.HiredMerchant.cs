using System.Data;
using Dapper;
using fb.protocol.marketplace;
using Http.Extension;
using Http.Reepository;
using Marketplace.Model;
using Marketplace.Service;

namespace Marketplace.Reepository
{
    public class HiredMerchantRepository : IRepository
    {
        private readonly DbContext _dbContext;

        public HiredMerchantRepository(DbContext dbContext)
        {
            _dbContext = dbContext;
        }

        public async Task CreateAsync(HiredMerchant merchant, IDbTransaction transaction)
        {
            var sql = $"""
                INSERT INTO `hired_merchant` (
                    `id`,
                    `world`,
                    `owner_id`,
                    `owner_name`,
                    `map`,
                    `x`,
                    `y`,
                    `direction`,
                    `status`,
                    `managed_date`,
                    `expire_date`)
                VALUES (
                    {merchant.Id.Escape()},
                    {merchant.World.Escape()},
                    {merchant.OwnerId.Escape()},
                    {merchant.OwnerName.Escape()},
                    {merchant.Map.Escape()},
                    {merchant.X.Escape()},
                    {merchant.Y.Escape()},
                    {merchant.Direction.Escape()},
                    {merchant.Status.Escape()},
                    {merchant.ManagedDate.Escape()},
                    {merchant.ExpireDate.Escape()})
                """;

            await transaction.Connection.ExecuteAsync(sql, null, transaction);
        }

        public async Task<List<HiredMerchant>> GetActiveAsync(uint world)
        {
            await using var conn = _dbContext.GetUnifiedConnection();
            var sql = $"""
                SELECT * FROM `hired_merchant`
                WHERE `world` = {world.Escape()}
                  AND `status` = {HiredMerchantStatus.Active.Escape()}
                  AND `expire_date` > UTC_TIMESTAMP(3)
                """;

            return (await conn.QueryAsync<HiredMerchant>(sql)).ToList();
        }

        public async Task<List<ulong>> GetExpiredIdsAsync(int limit)
        {
            await using var conn = _dbContext.GetUnifiedConnection();
            var sql = $"""
                SELECT `id` FROM `hired_merchant`
                WHERE `status` = {HiredMerchantStatus.Active.Escape()}
                  AND `expire_date` <= UTC_TIMESTAMP(3)
                ORDER BY `expire_date`
                LIMIT {limit}
                """;

            return (await conn.QueryAsync<ulong>(sql)).ToList();
        }

        public async Task<HiredMerchant> GetForUpdateAsync(ulong id, IDbTransaction transaction)
        {
            return await transaction.Connection.QueryFirstOrDefaultAsync<HiredMerchant>(
                $"SELECT * FROM `hired_merchant` WHERE `id` = {id.Escape()} FOR UPDATE", null, transaction);
        }

        public async Task SaveAsync(HiredMerchant merchant, IDbTransaction transaction)
        {
            var sql = $"""
                UPDATE `hired_merchant`
                SET `money` = {merchant.Money.Escape()},
                    `status` = {merchant.Status.Escape()},
                    `managed_date` = {merchant.ManagedDate.Escape()},
                    `updated_date` = UTC_TIMESTAMP(3)
                WHERE `id` = {merchant.Id.Escape()}
                """;

            await transaction.Connection.ExecuteAsync(sql, null, transaction);
        }

        public async Task<List<MarketplaceListing>> GetListingsForUpdateAsync(ulong merchantId, IDbTransaction transaction)
        {
            var sql = $"""
                SELECT * FROM `marketplace_listing`
                WHERE `merchant_id` = {merchantId.Escape()}
                  AND `status` = {ListingState.ACTIVE.Escape()}
                ORDER BY `id`
                FOR UPDATE
                """;

            return (await transaction.Connection.QueryAsync<MarketplaceListing>(sql, null, transaction)).ToList();
        }

        public Task SaveChangesAsync()
        {
            return Task.CompletedTask;
        }
    }
}
