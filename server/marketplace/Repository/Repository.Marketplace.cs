using Dapper;
using fb.protocol.marketplace;
using Http.Extension;
using Http.Reepository;
using Marketplace.Model;
using Marketplace.Service;

namespace Marketplace.Reepository
{
    public class MarketplaceRepository : IRepository
    {
        private readonly DbContext _dbContext;

        public MarketplaceRepository(DbContext dbContext)
        {
            _dbContext = dbContext;
        }

        public async Task<MarketplaceListing> GetListingByIdAsync(ulong listingId)
        {
            await using var conn = _dbContext.GetUnifiedConnection();
            var sql = $@"
                SELECT * FROM `marketplace_listing` 
                WHERE `id` = {listingId.Escape()}
                    AND `status` != {ListingState.EXPIRED.Escape()}
                    AND `status` != {ListingState.ABORTED.Escape()}";

            return await conn.QueryFirstOrDefaultAsync<MarketplaceListing>(sql);
        }

        public async Task<MarketplaceListing> GetAnyListingByIdForUpdateAsync(ulong listingId, System.Data.IDbTransaction transaction)
        {
            var sql = $@"
                SELECT * FROM `marketplace_listing`
                WHERE `id` = {listingId.Escape()}
                FOR UPDATE";

            return await transaction.Connection.QueryFirstOrDefaultAsync<MarketplaceListing>(sql, null, transaction);
        }

        public async Task<MarketplaceListing> GetArchivedListingByIdAsync(ulong listingId, System.Data.IDbTransaction transaction)
        {
            var sql = $@"
                SELECT * FROM `marketplace_listing_archive`
                WHERE `id` = {listingId.Escape()}";

            return await transaction.Connection.QueryFirstOrDefaultAsync<MarketplaceListing>(sql, null, transaction);
        }

        public async Task CreateAbortedListingAsync(
            ulong listingId,
            uint world,
            uint sellerId,
            uint itemModel,
            ushort remainingCount,
            uint? itemDurability,
            string itemCustomName,
            ulong? itemUid,
            ulong price,
            System.Data.IDbTransaction transaction)
        {
            var sql = $"""
                INSERT INTO `marketplace_listing` (
                    `id`,
                    `world`,
                    `seller_id`,
                    `item_model`,
                    `remaining_count`,
                    `item_durability`,
                    `item_custom_name`,
                    `item_uid`,
                    `price`,
                    `status`,
                    `expire_date`)
                VALUES (
                    {listingId.Escape()},
                    {world.Escape()},
                    {sellerId.Escape()},
                    {itemModel.Escape()},
                    {remainingCount.Escape()},
                    {(itemDurability.HasValue ? itemDurability.Value.Escape() : "NULL")},
                    {(itemCustomName != null ? itemCustomName.Escape() : "NULL")},
                    {itemUid.Escape()},
                    {price.Escape()},
                    {ListingState.ABORTED.Escape()},
                    UTC_TIMESTAMP(3))
                ON DUPLICATE KEY UPDATE `id` = `id`
                """;

            await transaction.Connection.ExecuteAsync(sql, null, transaction);
        }

        public async Task<MarketplaceListing> GetListingByIdForUpdateAsync(ulong listingId, System.Data.IDbTransaction transaction = null)
        {
            var sql = $@"
                SELECT * FROM `marketplace_listing` 
                WHERE `id` = {listingId.Escape()} AND `status` = {ListingState.ACTIVE.Escape()} AND `expire_date` > UTC_TIMESTAMP(3)
                FOR UPDATE";

            if (transaction != null)
            {
                return await transaction.Connection.QueryFirstOrDefaultAsync<MarketplaceListing>(sql, null, transaction);
            }
            else
            {
                await using var conn = _dbContext.GetUnifiedConnection();
                return await conn.QueryFirstOrDefaultAsync<MarketplaceListing>(sql);
            }
        }

        public async Task<List<MarketplaceListing>> GetListingsByIdsAsync(List<ulong> listingIds)
        {
            if (listingIds == null || listingIds.Count == 0)
            {
                return new List<MarketplaceListing>();
            }

            await using var conn = _dbContext.GetUnifiedConnection();
            var parameters = new DynamicParameters();
            parameters.Add("ListingIds", listingIds);

            var sql = $@"
                SELECT * FROM `marketplace_listing`
                WHERE `id` IN @ListingIds";

            return (await conn.QueryAsync<MarketplaceListing>(sql, parameters)).ToList();
        }

        public async Task<Dictionary<ulong, MarketplacePurchase>> GetPurchasesByListingIdsAndBuyerAsync(
            List<ulong> listingIds,
            uint buyerId)
        {
            if (listingIds == null || listingIds.Count == 0)
            {
                return new Dictionary<ulong, MarketplacePurchase>();
            }

            await using var conn = _dbContext.GetUnifiedConnection();
            var parameters = new DynamicParameters();
            parameters.Add("ListingIds", listingIds);
            parameters.Add("BuyerId", buyerId);

            var sql = @"
                SELECT * FROM `marketplace_purchase` 
                WHERE `listing_id` IN @ListingIds AND `buyer_id` = @BuyerId AND `aborted` = 0";

            // A buyer can buy the same listing more than once (partial purchases), so the rows are summed per listing.
            var purchases = await conn.QueryAsync<MarketplacePurchase>(sql, parameters);
            return purchases
                .GroupBy(p => p.ListingId)
                .ToDictionary(g => g.Key, g =>
                {
                    var latest = g.MaxBy(p => p.CreatedDate);
                    return new MarketplacePurchase
                    {
                        Id = latest.Id,
                        World = latest.World,
                        ListingId = g.Key,
                        BuyerId = buyerId,
                        PurchaseCount = (ushort)g.Sum(p => p.PurchaseCount),
                        PurchasePrice = g.Aggregate(0UL, (sum, p) => sum + p.PurchasePrice),
                        CreatedDate = latest.CreatedDate
                    };
                });
        }


        public async Task<ulong> CreateListingAsync(
            ulong listingId,
            uint world,
            uint sellerId,
            uint itemModel,
            ushort remainingCount,
            uint? itemDurability,
            string itemCustomName,
            ulong? itemUid,
            ulong price,
            DateTime expireDate,
            ulong? merchantId = null,
            System.Data.IDbTransaction transaction = null)
        {
            var sql = $"""
                INSERT INTO `marketplace_listing` (
                    `id`,
                    `world`,
                    `seller_id`,
                    `item_model`,
                    `remaining_count`,
                    `item_durability`,
                    `item_custom_name`,
                    `item_uid`,
                    `price`,
                    `merchant_id`,
                    `status`,
                    `expire_date`)
                VALUES (
                    {listingId.Escape()},
                    {world.Escape()},
                    {sellerId.Escape()},
                    {itemModel.Escape()},
                    {remainingCount.Escape()},
                    {(itemDurability.HasValue ? itemDurability.Value.Escape() : "NULL")},
                    {(itemCustomName != null ? itemCustomName.Escape() : "NULL")},
                    {itemUid.Escape()},
                    {price.Escape()},
                    {merchantId.Escape()},
                    {ListingState.ACTIVE.Escape()},
                    {expireDate.Escape()})
                """;

            if (transaction != null)
            {
                await transaction.Connection.ExecuteAsync(sql, null, transaction);
            }
            else
            {
                await using var conn = _dbContext.GetUnifiedConnection();
                await conn.ExecuteAsync(sql);
            }
            return listingId;
        }

        public async Task<bool> UpdateListingStatusAsync(
            ulong listingId,
            ListingState status,
            System.Data.IDbTransaction transaction = null)
        {
            var sql = $@"
                UPDATE `marketplace_listing` 
                SET `status` = {status.Escape()},
                    `updated_date` = UTC_TIMESTAMP(3)
                WHERE `id` = {listingId.Escape()}
                    AND `status` = {ListingState.ACTIVE.Escape()}";

            int rowsAffected;
            if (transaction != null)
            {
                rowsAffected = await transaction.Connection.ExecuteAsync(sql, null, transaction);
            }
            else
            {
                await using var conn = _dbContext.GetUnifiedConnection();
                rowsAffected = await conn.ExecuteAsync(sql);
            }

            return rowsAffected > 0;
        }

        public async Task<(bool Success, ushort NewRemainingCount, bool IsSold)> UpdateListingAsync(
            ulong listingId,
            ushort purchaseCount,
            System.Data.IDbTransaction transaction = null)
        {
            // First, get current remaining_count with row lock
            var listing = await GetListingByIdForUpdateAsync(listingId, transaction);
            if (listing == null)
            {
                return (false, 0, false);
            }

            var currentRemaining = listing.RemainingCount;
            if (currentRemaining < purchaseCount)
            {
                // Not enough items available
                return (false, currentRemaining, false);
            }

            var newRemaining = (ushort)(currentRemaining - purchaseCount);
            var isSold = newRemaining == 0;
            var newStatus = isSold ? ListingState.SOLD : ListingState.ACTIVE;

            var sql = $@"
                UPDATE `marketplace_listing` 
                SET `remaining_count` = {newRemaining.Escape()},
                    `status` = {newStatus.Escape()},
                    `sold_date` = {(isSold ? "UTC_TIMESTAMP(3)" : "NULL")},
                    `updated_date` = UTC_TIMESTAMP(3)
                WHERE `id` = {listingId.Escape()} 
                    AND `status` = {ListingState.ACTIVE.Escape()} 
                    AND `remaining_count` >= {purchaseCount.Escape()}";

            int rowsAffected;
            if (transaction != null)
            {
                rowsAffected = await transaction.Connection.ExecuteAsync(sql, null, transaction);
            }
            else
            {
                await using var conn = _dbContext.GetUnifiedConnection();
                rowsAffected = await conn.ExecuteAsync(sql);
            }

            return (rowsAffected > 0, newRemaining, isSold);
        }

        public async Task<bool> CheckListingIdExistsAsync(ulong listingId)
        {
            await using var conn = _dbContext.GetUnifiedConnection();
            var sql = $@"
                SELECT COUNT(*) FROM `marketplace_listing` 
                WHERE `id` = {listingId.Escape()}";

            var count = await conn.QuerySingleAsync<int>(sql);
            return count > 0;
        }

        public async Task<List<MarketplaceListing>> SearchListingsAsync(
            List<uint> itemModelIds,
            ulong? minPrice,
            ulong? maxPrice,
            uint? sellerId,
            string sortBy,
            int page,
            int pageSize,
            System.Data.IDbTransaction transaction = null)
        {
            // Build WHERE conditions
            var whereConditions = new List<string> { $"`status` = {ListingState.ACTIVE.Escape()}", "`merchant_id` IS NULL", "`expire_date` > UTC_TIMESTAMP(3)" };
            var parameters = new DynamicParameters();

            if (itemModelIds != null && itemModelIds.Count > 0)
            {
                var escapedIds = string.Join(", ", itemModelIds.Select(id => id.Escape()));
                whereConditions.Add($"`item_model` IN ({escapedIds})");
            }

            if (minPrice.HasValue)
            {
                whereConditions.Add("`price` >= @MinPrice");
                parameters.Add("MinPrice", minPrice.Value);
            }

            if (maxPrice.HasValue)
            {
                whereConditions.Add("`price` <= @MaxPrice");
                parameters.Add("MaxPrice", maxPrice.Value);
            }

            if (sellerId.HasValue)
            {
                whereConditions.Add("`seller_id` = @SellerId");
                parameters.Add("SellerId", sellerId.Value);
            }

            var whereClause = string.Join(" AND ", whereConditions);

            // Build ORDER BY clause
            var orderByClause = sortBy switch
            {
                "price_asc" => "ORDER BY `price` ASC",
                "price_desc" => "ORDER BY `price` DESC",
                "name_price_asc" => "ORDER BY `item_model` ASC, `price` ASC",
                "created_desc" => "ORDER BY `created_date` DESC",
                _ => "ORDER BY `created_date` DESC"
            };

            // Query single database with sorting
            var sql = $@"
                SELECT * FROM `marketplace_listing` 
                WHERE {whereClause}
                {orderByClause}
                LIMIT {pageSize} OFFSET {(page - 1) * pageSize}";

            if (transaction != null)
            {
                return (await transaction.Connection.QueryAsync<MarketplaceListing>(sql, parameters, transaction)).ToList();
            }
            else
            {
                await using var conn = _dbContext.GetUnifiedConnection();
                return (await conn.QueryAsync<MarketplaceListing>(sql, parameters)).ToList();
            }
        }

        public async Task<int> CountListingsAsync(
            List<uint> itemModelIds,
            ulong? minPrice,
            ulong? maxPrice,
            uint? sellerId,
            System.Data.IDbTransaction transaction = null)
        {
            // Build WHERE conditions
            var whereConditions = new List<string> { $"`status` = {ListingState.ACTIVE.Escape()}", "`merchant_id` IS NULL", "`expire_date` > UTC_TIMESTAMP(3)" };
            var parameters = new DynamicParameters();

            if (itemModelIds != null && itemModelIds.Count > 0)
            {
                var escapedIds = string.Join(", ", itemModelIds.Select(id => id.Escape()));
                whereConditions.Add($"`item_model` IN ({escapedIds})");
            }

            if (minPrice.HasValue)
            {
                whereConditions.Add("`price` >= @MinPrice");
                parameters.Add("MinPrice", minPrice.Value);
            }

            if (maxPrice.HasValue)
            {
                whereConditions.Add("`price` <= @MaxPrice");
                parameters.Add("MaxPrice", maxPrice.Value);
            }

            if (sellerId.HasValue)
            {
                whereConditions.Add("`seller_id` = @SellerId");
                parameters.Add("SellerId", sellerId.Value);
            }

            var whereClause = string.Join(" AND ", whereConditions);

            // Query single database
            var sql = $"SELECT COUNT(*) FROM `marketplace_listing` WHERE {whereClause}";

            if (transaction != null)
            {
                return await transaction.Connection.QuerySingleAsync<int>(sql, parameters, transaction);
            }
            else
            {
                await using var conn = _dbContext.GetUnifiedConnection();
                return await conn.QuerySingleAsync<int>(sql, parameters);
            }
        }

        public async Task<int> CountActiveListingsBySellerAsync(uint sellerId)
        {
            await using var conn = _dbContext.GetUnifiedConnection();
            var sql = $@"
                SELECT COUNT(*) FROM `marketplace_listing` 
                WHERE `seller_id` = {sellerId.Escape()} 
                    AND `status` = {ListingState.ACTIVE.Escape()} 
                    AND `merchant_id` IS NULL
                    AND `expire_date` > UTC_TIMESTAMP(3)";

            return await conn.QuerySingleAsync<int>(sql);
        }

        public Task SaveChangesAsync()
        {
            return Task.CompletedTask;
        }
    }
}
