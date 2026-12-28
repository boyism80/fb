using Dapper;
using fb.protocol.marketplace;
using Fb.Model;
using Fb.Model.EnumValue;
using Http;
using Http.Extension;
using Http.Service;
using Marketplace.Extension;
using Marketplace.Model;
using MySqlConnector;

namespace Marketplace.Services;

public class PurchaseItemResult
{
    public MarketplaceListing Listing { get; set; }
    public ushort ActualPurchaseCount { get; set; }
    public ulong RefundAmount { get; set; }
}

public class ListingWithPurchase
{
    public MarketplaceListing Listing { get; set; }
    public MarketplacePurchase Purchase { get; set; }
}

public class MarketplaceService
{
    private readonly MarketplaceParcelBackgroundService _parcelSender;
    private readonly Marketplace.Service.DbContext _dbContext;
    private readonly LogService _logService;
    private readonly HiredMerchantService _hiredMerchants;

    public MarketplaceService(
        MarketplaceParcelBackgroundService parcelSender,
        Marketplace.Service.DbContext dbContext,
        LogService logService,
        HiredMerchantService hiredMerchants)
    {
        _parcelSender = parcelSender;
        _dbContext = dbContext;
        _logService = logService;
        _hiredMerchants = hiredMerchants;
    }

    public async Task ListItemAsync(
        uint world,
        uint characterId,
        ulong listingId,
        uint itemModel,
        ushort remainingCount,
        uint? itemDurability,
        string itemCustomName,
        ulong? itemUid,
        ulong price,
        TimeSpan expireTime,
        DateTime deadline,
        ulong? merchantId = null)
    {
        // Check if listing ID already exists
        if (await _dbContext.Marketplace.CheckListingIdExistsAsync(listingId))
        {
            await _logService.WriteAsync("marketplace_list_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                error = "listing_id_already_exists"
            });
            throw new LogicException(ErrorCode.MarketplaceIdAlreadyExists);
        }

        if (!Table.Item.TryGetValue(itemModel, out var itemDefinition))
        {
            await _logService.WriteAsync("marketplace_list_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                item_model = itemModel,
                error = "item_model_not_found"
            });
            throw new LogicException(ErrorCode.MarketplaceItemNotFound);
        }

        if (!itemDefinition.Trade)
        {
            await _logService.WriteAsync("marketplace_list_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                item_model = itemModel,
                error = "item_not_tradeable"
            });
            throw new LogicException(ErrorCode.MarketplaceItemNotTradeable);
        }

        if (itemDefinition.Duration != null)
        {
            await _logService.WriteAsync("marketplace_list_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                item_model = itemModel,
                error = "item_has_duration"
            });
            throw new LogicException(ErrorCode.MarketplaceItemNotTradeable);
        }

        if (remainingCount > 0 && price > ulong.MaxValue / remainingCount)
        {
            await _logService.WriteAsync("marketplace_list_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                item_model = itemModel,
                remaining_count = remainingCount,
                price,
                error = "invalid_price"
            });
            throw new LogicException(ErrorCode.MarketplaceInvalidPrice);
        }

        // Check listing limit for seller. A hired merchant has its own limit.
        var activeListingCount = merchantId.HasValue ? 0 : await _dbContext.Marketplace.CountActiveListingsBySellerAsync(characterId);
        if (activeListingCount >= Fb.Model.ConstValue.Marketplace.ListingLimit)
        {
            await _logService.WriteAsync("marketplace_list_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                error = "listing_limit_exceeded",
                active_count = activeListingCount,
                limit = Fb.Model.ConstValue.Marketplace.ListingLimit
            });
            throw new LogicException(ErrorCode.MarketplaceListingLimitExceeded);
        }

        // Log before creating listing
        await _logService.WriteAsync("marketplace_list", new
        {
            character_id = characterId,
            listing_id = listingId,
            item_model = itemModel,
            item_uid = itemUid,
            remaining_count = remainingCount,
            price = price,
            expire_hours = expireTime.ToString()
        });

        if (DateTime.UtcNow > deadline)
        {
            await _logService.WriteAsync("marketplace_list_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                error = "request_expired"
            });
            throw new LogicException(ErrorCode.MarketplaceRequestExpired);
        }

        // The primary key is the final check: an abort tombstone may land between the pre-check and this insert.
        try
        {
            await using var conn = _dbContext.GetUnifiedConnection();
            await conn.OpenAsync();
            await using var transaction = await conn.BeginTransactionAsync(System.Data.IsolationLevel.ReadCommitted);
            var expireDate = merchantId.HasValue
                ? (await _hiredMerchants.LockForListingAsync(characterId, merchantId.Value, transaction)).ExpireDate
                : DateTime.UtcNow + expireTime;
            await _dbContext.Marketplace.CreateListingAsync(
                listingId,
                world,
                characterId,
                itemModel,
                remainingCount,
                itemDurability,
                itemCustomName,
                itemUid,
                price,
                expireDate,
                merchantId,
                transaction);
            await transaction.CommitAsync();
        }
        catch (MySqlException e) when (e.ErrorCode == MySqlErrorCode.DuplicateKeyEntry)
        {
            await _logService.WriteAsync("marketplace_list_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                error = "listing_id_already_exists"
            });
            throw new LogicException(ErrorCode.MarketplaceIdAlreadyExists);
        }

        // Log successful listing creation
        await _logService.WriteAsync("marketplace_list_success", new
        {
            character_id = characterId,
            listing_id = listingId
        });
    }

    public async Task<bool> AbortListAsync(
        uint world,
        uint characterId,
        ulong listingId,
        uint itemModel,
        ushort remainingCount,
        uint? itemDurability,
        string itemCustomName,
        ulong? itemUid,
        ulong price)
    {
        // A listing that is not found anywhere gets an ABORTED tombstone, so a late list request fails on the primary key.
        await using var conn = _dbContext.GetUnifiedConnection();
        await conn.OpenAsync();
        await using var transaction = await conn.BeginTransactionAsync(System.Data.IsolationLevel.ReadCommitted);

        var listing = await _dbContext.Marketplace.GetAnyListingByIdForUpdateAsync(listingId, transaction)
            ?? await _dbContext.Marketplace.GetArchivedListingByIdAsync(listingId, transaction);
        var tombstone = false;
        if (listing == null)
        {
            await _dbContext.Marketplace.CreateAbortedListingAsync(
                listingId,
                world,
                characterId,
                itemModel,
                remainingCount,
                itemDurability,
                itemCustomName,
                itemUid,
                price,
                transaction);
            listing = await _dbContext.Marketplace.GetAnyListingByIdForUpdateAsync(listingId, transaction)
                ?? throw new LogicException(ErrorCode.Unhandled);
            tombstone = listing.Status == ListingState.ABORTED;
        }
        await transaction.CommitAsync();

        if (listing.SellerId != characterId)
        {
            throw new LogicException(ErrorCode.MarketplaceNotListingOwner);
        }

        var created = listing.Status != ListingState.ABORTED;
        await _logService.WriteAsync("marketplace_abort_list", new
        {
            character_id = characterId,
            listing_id = listingId,
            created = created,
            status = tombstone ? "tombstone" : listing.Status.ToString()
        });
        return created;
    }

    public async Task CancelListingAsync(uint world, uint characterId, ulong listingId)
    {
        // Log before cancel
        await _logService.WriteAsync("marketplace_cancel", new
        {
            character_id = characterId,
            listing_id = listingId
        });

        var listing = await _dbContext.Marketplace.GetListingByIdAsync(listingId);
        if (listing == null)
        {
            await _logService.WriteAsync("marketplace_cancel_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                error = "listing_not_found"
            });
            throw new LogicException(ErrorCode.MarketplaceListingNotFound);
        }

        if (listing.SellerId != characterId)
        {
            await _logService.WriteAsync("marketplace_cancel_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                error = "not_owner"
            });
            throw new LogicException(ErrorCode.MarketplaceNotListingOwner);
        }

        if (listing.Status != ListingState.ACTIVE)
        {
            // Check if already cancelled or sold
            if (listing.Status == ListingState.CANCELLED)
            {
                await _logService.WriteAsync("marketplace_cancel_failed", new
                {
                    character_id = characterId,
                    listing_id = listingId,
                    error = "already_cancelled"
                });
                throw new LogicException(ErrorCode.MarketplaceListingAlreadyCancelled);
            }
            if (listing.Status == ListingState.SOLD)
            {
                await _logService.WriteAsync("marketplace_cancel_failed", new
                {
                    character_id = characterId,
                    listing_id = listingId,
                    error = "already_sold"
                });
                throw new LogicException(ErrorCode.MarketplaceListingAlreadySold);
            }
            await _logService.WriteAsync("marketplace_cancel_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                error = "invalid_status"
            });
            throw new LogicException(ErrorCode.MarketplaceListingNotFound);
        }

        await using var conn = _dbContext.GetUnifiedConnection();
        await conn.OpenAsync();
        await using var transaction = await conn.BeginTransactionAsync();

        // The snapshot above only selects the error code; purchase and expire may have changed the row since
        var lockedListing = await _dbContext.Marketplace.GetListingByIdForUpdateAsync(listingId, transaction);
        if (lockedListing == null)
        {
            await transaction.RollbackAsync();
            await _logService.WriteAsync("marketplace_cancel_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                error = "listing_not_found_or_inactive"
            });
            throw new LogicException(ErrorCode.MarketplaceListingNotFound);
        }

        if (await _dbContext.Marketplace.UpdateListingStatusAsync(lockedListing.Id, ListingState.CANCELLED, transaction) == false)
        {
            await transaction.RollbackAsync();
            await _logService.WriteAsync("marketplace_cancel_failed", new
            {
                character_id = characterId,
                listing_id = listingId,
                error = "concurrent_status_change"
            });
            throw new LogicException(ErrorCode.MarketplaceListingNotFound);
        }

        // Return remaining items to seller via storage_box
        var parcel = lockedListing.MerchantId.HasValue ? HiredMerchantService.ItemParcel(lockedListing) : new MarketplaceParcel
        {
            ExternalRef = $"marketplace:cancel:{lockedListing.Id}",
            World = world,
            User = lockedListing.SellerId,
            Title = Fb.Model.ConstValue.String.MessageMarketplaceListingCancelledTitle,
            Message = Fb.Model.ConstValue.String.MessageMarketplaceListingCancelledMessage,
            Attachments =
            [
                new Fb.Model.Dsl.Item
                {
                    Id = lockedListing.ItemModel,
                    Count = lockedListing.RemainingCount,
                    Durability = lockedListing.ItemDurability,
                    CustomName = lockedListing.ItemCustomName,
                    Percent = 100.0,
                    Uid = lockedListing.ItemUid
                }.ToDSL()
            ]
        };
        await _dbContext.MarketplaceParcel.CreateAsync(parcel, transaction);

        await transaction.CommitAsync();
        _parcelSender.Wake();

        // Log successful cancellation
        await _logService.WriteAsync("marketplace_cancel_success", new
        {
            character_id = characterId,
            listing_id = listingId
        });
    }

    public async Task<uint> ClearListingsAsync(uint adminId)
    {
        await _logService.WriteAsync("marketplace_clear", new
        {
            admin_id = adminId
        });

        var cleared = 0u;
        while (true)
        {
            await using var conn = _dbContext.GetUnifiedConnection();
            await conn.OpenAsync();
            await using var transaction = await conn.BeginTransactionAsync();

            // A purchase holds its row. Wait and retry so a rolled-back purchase is still cleared.
            var listings = (await conn.QueryAsync<MarketplaceListing>($@"
                SELECT * FROM `marketplace_listing`
                WHERE `status` = {ListingState.ACTIVE.Escape()} AND `merchant_id` IS NULL
                ORDER BY `id`
                LIMIT 100
                FOR UPDATE SKIP LOCKED", null, transaction)).ToList();
            if (listings.Count == 0)
            {
                var remaining = await conn.ExecuteScalarAsync<long>($@"
                    SELECT COUNT(*) FROM `marketplace_listing`
                    WHERE `status` = {ListingState.ACTIVE.Escape()} AND `merchant_id` IS NULL", null, transaction);
                await transaction.CommitAsync();
                if (remaining == 0)
                {
                    break;
                }

                await Task.Delay(TimeSpan.FromMilliseconds(200));
                continue;
            }

            var parameters = new DynamicParameters();
            parameters.Add("ListingIds", listings.Select(x => x.Id).ToList());
            await conn.ExecuteAsync($@"
                UPDATE `marketplace_listing`
                SET `status` = {ListingState.CANCELLED.Escape()},
                    `updated_date` = UTC_TIMESTAMP(3)
                WHERE `id` IN @ListingIds
                  AND `status` = {ListingState.ACTIVE.Escape()}", parameters, transaction);

            foreach (var listing in listings)
            {
                var parcel = ListingReturnParcel.WithFeeRefund(
                    listing,
                    $"marketplace:clear:{listing.Id}",
                    Fb.Model.ConstValue.String.MessageMarketplaceListingClearedTitle,
                    Fb.Model.ConstValue.String.MessageMarketplaceListingClearedMessage,
                    Fb.Model.ConstValue.String.MessageMarketplaceListingClearedMessageWithFee);
                await _dbContext.MarketplaceParcel.CreateAsync(parcel, transaction);
            }

            await transaction.CommitAsync();
            _parcelSender.Wake();

            foreach (var listing in listings)
            {
                await _logService.WriteAsync("marketplace_clear_listing", new
                {
                    admin_id = adminId,
                    listing_id = listing.Id,
                    seller_id = listing.SellerId,
                    refund = ListingReturnParcel.RegistrationFee(listing)
                });
            }

            cleared += (uint)listings.Count;
        }

        await _logService.WriteAsync("marketplace_clear_success", new
        {
            admin_id = adminId,
            count = cleared
        });
        return cleared;
    }

    public async Task<PurchaseItemResult> PurchaseItemAsync(
        uint world,
        uint buyerId,
        ulong listingId,
        ushort purchaseCount,
        ulong purchaseId,
        DateTime deadline)
    {
        // Check if purchase ID already exists
        if (await _dbContext.MarketplacePurchase.CheckPurchaseIdExistsAsync(purchaseId))
        {
            await _logService.WriteAsync("marketplace_purchase_failed", new
            {
                buyer_id = buyerId,
                listing_id = listingId,
                purchase_id = purchaseId,
                error = "purchase_id_already_exists"
            });
            throw new LogicException(ErrorCode.MarketplaceIdAlreadyExists);
        }

        // Log before purchase
        await _logService.WriteAsync("marketplace_purchase", new
        {
            buyer_id = buyerId,
            listing_id = listingId,
            purchase_id = purchaseId,
            purchase_count = purchaseCount
        });

        // Use transaction to ensure atomicity
        await using var conn = _dbContext.GetUnifiedConnection();
        await conn.OpenAsync();
        await using var transaction = await conn.BeginTransactionAsync();
        var finished = false;

        try
        {
            var merchantId = (await _dbContext.Marketplace.GetListingByIdAsync(listingId))?.MerchantId;
            var merchant = merchantId.HasValue ? await _hiredMerchants.LockForSaleAsync(merchantId.Value, transaction) : null;

            // Load listing with row lock to prevent double-purchase
            var listing = await _dbContext.Marketplace.GetListingByIdForUpdateAsync(listingId, transaction);
            if (listing == null || (merchant != null && listing.Price == 0))
            {
                await transaction.RollbackAsync();
                finished = true;
                await _logService.WriteAsync("marketplace_purchase_failed", new
                {
                    buyer_id = buyerId,
                    listing_id = listingId,
                    purchase_id = purchaseId,
                    error = "listing_not_found_or_inactive"
                });
                throw new LogicException(ErrorCode.MarketplaceListingNotFound);
            }

            // Determine actual purchase count (may be less than requested if insufficient stock)
            var actualPurchaseCount = (ushort)Math.Min(purchaseCount, listing.RemainingCount);
            if (actualPurchaseCount == 0)
            {
                await transaction.RollbackAsync();
                finished = true;
                await _logService.WriteAsync("marketplace_purchase_failed", new
                {
                    buyer_id = buyerId,
                    listing_id = listingId,
                    purchase_id = purchaseId,
                    error = "insufficient_stock"
                });
                throw new LogicException(ErrorCode.MarketplaceInsufficientStock);
            }

            if (listing.Price > 0 && purchaseCount > ulong.MaxValue / listing.Price)
            {
                await transaction.RollbackAsync();
                finished = true;
                await _logService.WriteAsync("marketplace_purchase_failed", new
                {
                    buyer_id = buyerId,
                    listing_id = listingId,
                    purchase_id = purchaseId,
                    error = "invalid_price"
                });
                throw new LogicException(ErrorCode.MarketplaceInvalidPrice);
            }

            // Calculate prices
            var expectedPrice = listing.Price * purchaseCount;
            var actualPrice = listing.Price * actualPurchaseCount;
            var refundAmount = expectedPrice - actualPrice;

            // Update listing (decrement remaining_count, update status/sold_date if needed)
            var (updateSuccess, newRemainingCount, isSold) = await _dbContext.Marketplace.UpdateListingAsync(
                listingId,
                actualPurchaseCount,
                transaction);

            if (!updateSuccess)
            {
                // Another transaction already purchased or insufficient stock
                await transaction.RollbackAsync();
                finished = true;
                await _logService.WriteAsync("marketplace_purchase_failed", new
                {
                    buyer_id = buyerId,
                    listing_id = listingId,
                    purchase_id = purchaseId,
                    error = "concurrent_purchase_conflict_or_insufficient_stock"
                });
                throw new LogicException(ErrorCode.MarketplaceInsufficientStock);
            }

            // The primary key is the final check: an abort tombstone may land between the pre-check and this insert.
            try
            {
                await _dbContext.MarketplacePurchase.CreatePurchaseAsync(
                    purchaseId,
                    world,
                    listingId,
                    buyerId,
                    actualPurchaseCount,
                    actualPrice,
                    transaction);
            }
            catch (MySqlException e) when (e.ErrorCode == MySqlErrorCode.DuplicateKeyEntry)
            {
                await transaction.RollbackAsync();
                finished = true;
                await _logService.WriteAsync("marketplace_purchase_failed", new
                {
                    buyer_id = buyerId,
                    listing_id = listingId,
                    purchase_id = purchaseId,
                    error = "purchase_id_already_exists"
                });
                throw new LogicException(ErrorCode.MarketplaceIdAlreadyExists);
            }

            var itemName = "unknown item name";
            if (Table.Item.TryGetValue(listing.ItemModel, out var itemModel))
            {
                itemName = itemModel.Name;
            }

            var saleParcel = new MarketplaceParcel
            {
                ExternalRef = $"marketplace:sale:{purchaseId}",
                World = listing.World,
                User = listing.SellerId,
                Title = Fb.Model.ConstValue.String.MessageMarketplaceSaleTitle,
                Message = string.Format(Fb.Model.ConstValue.String.MessageMarketplaceSaleMessage.ToCSharpFormat(), itemName, actualPurchaseCount, actualPrice),
                Attachments = [new Fb.Model.Dsl.Money { Value = actualPrice }.ToDSL()]
            };
            if (merchant != null)
            {
                await _hiredMerchants.PayAsync(merchant, actualPrice, transaction);
            }
            else
            {
                await _dbContext.MarketplaceParcel.CreateAsync(saleParcel, transaction);
            }

            var buyerAttachments = new List<Fb.Model.Dsl>
            {
                new Fb.Model.Dsl.Item
                {
                    Id = listing.ItemModel,
                    Count = actualPurchaseCount,
                    Durability = listing.ItemDurability,
                    CustomName = listing.ItemCustomName,
                    Percent = 100.0,
                    Uid = listing.ItemUid
                }.ToDSL()
            };

            if (refundAmount > 0)
            {
                buyerAttachments.Add(new Fb.Model.Dsl.Money { Value = refundAmount }.ToDSL());
            }

            string buyerTitle;
            string buyerMessage;
            if (refundAmount > 0)
            {
                buyerTitle = Fb.Model.ConstValue.String.MessageMarketplacePurchaseRefundTitle;
                buyerMessage = string.Format(Fb.Model.ConstValue.String.MessageMarketplacePurchaseRefundMessage.ToCSharpFormat(), itemName, actualPurchaseCount, actualPrice, refundAmount);
            }
            else
            {
                buyerTitle = Fb.Model.ConstValue.String.MessageMarketplacePurchaseTitle;
                buyerMessage = string.Format(Fb.Model.ConstValue.String.MessageMarketplacePurchaseMessage.ToCSharpFormat(), itemName, actualPurchaseCount, actualPrice);
            }

            if (merchant != null)
            {
                buyerTitle = Fb.Model.ConstValue.String.MessageHiredMerchantPurchaseTitle;
            }

            var buyParcel = new MarketplaceParcel
            {
                ExternalRef = $"marketplace:buy:{purchaseId}",
                World = world,
                User = buyerId,
                Title = buyerTitle,
                Message = buyerMessage,
                Attachments = buyerAttachments
            };
            await _dbContext.MarketplaceParcel.CreateAsync(buyParcel, transaction);

            if (DateTime.UtcNow > deadline)
            {
                await transaction.RollbackAsync();
                finished = true;
                await _logService.WriteAsync("marketplace_purchase_failed", new
                {
                    buyer_id = buyerId,
                    listing_id = listingId,
                    purchase_id = purchaseId,
                    error = "request_expired"
                });
                throw new LogicException(ErrorCode.MarketplaceRequestExpired);
            }

            await transaction.CommitAsync();
            finished = true;
            _parcelSender.Wake();

            // Log successful purchase
            await _logService.WriteAsync("marketplace_purchase_success", new
            {
                buyer_id = buyerId,
                listing_id = listingId,
                purchase_id = purchaseId,
                seller_id = listing.SellerId,
                expected_count = purchaseCount,
                actual_count = actualPurchaseCount,
                expected_price = expectedPrice,
                actual_price = actualPrice,
                refund_amount = refundAmount
            });

            // Return listing with purchase information
            return new PurchaseItemResult
            {
                Listing = listing,
                ActualPurchaseCount = actualPurchaseCount,
                RefundAmount = refundAmount
            };
        }
        catch (Exception ex)
        {
            // Guarded paths already rolled back and logged; after commit the purchase has succeeded.
            if (finished == false)
            {
                await transaction.RollbackAsync();
                await _logService.WriteAsync("marketplace_purchase_failed", new
                {
                    buyer_id = buyerId,
                    listing_id = listingId,
                    purchase_id = purchaseId,
                    error = ex.Message
                });
            }
            throw;
        }
    }

    public async Task<bool> AbortPurchaseAsync(uint world, uint buyerId, ulong listingId, ulong purchaseId)
    {
        // A purchase that is not found gets an aborted tombstone, so a late purchase request fails on the primary key.
        await using var conn = _dbContext.GetUnifiedConnection();
        await conn.OpenAsync();
        await using var transaction = await conn.BeginTransactionAsync(System.Data.IsolationLevel.ReadCommitted);

        var purchase = await _dbContext.MarketplacePurchase.GetAnyPurchaseByIdForUpdateAsync(purchaseId, transaction);
        if (purchase == null)
        {
            await _dbContext.MarketplacePurchase.CreateAbortedPurchaseAsync(purchaseId, world, listingId, buyerId, transaction);
            purchase = await _dbContext.MarketplacePurchase.GetAnyPurchaseByIdForUpdateAsync(purchaseId, transaction)
                ?? throw new LogicException(ErrorCode.Unhandled);
        }
        await transaction.CommitAsync();

        if (purchase.BuyerId != buyerId)
        {
            throw new LogicException(ErrorCode.MarketplaceIdAlreadyExists);
        }

        var purchased = purchase.Aborted == false;
        await _logService.WriteAsync("marketplace_abort_purchase", new
        {
            buyer_id = buyerId,
            listing_id = listingId,
            purchase_id = purchaseId,
            purchased = purchased
        });
        return purchased;
    }

    public async Task<MarketplaceSearchResult> SearchItemsAsync(MarketplaceSearchOption option)
    {
        // Validate page number
        if (option.Page < 1)
        {
            throw new LogicException(ErrorCode.MarketplaceInvalidPageNumber);
        }

        // Convert item name to item model IDs
        List<uint> itemModelIds = null;
        if (!string.IsNullOrEmpty(option.ItemName))
        {
            itemModelIds = Table.Item.NameToItemModelIds(option.ItemName);
            if (itemModelIds.Count == 0)
            {
                return new MarketplaceSearchResult();
            }
        }

        // Use transaction to ensure atomicity between search and count
        await using var conn = _dbContext.GetUnifiedConnection();
        await conn.OpenAsync();
        await using var transaction = await conn.BeginTransactionAsync();

        try
        {
            // Search listings and count within the same transaction
            var listings = await _dbContext.Marketplace.SearchListingsAsync(
                itemModelIds,
                option.MinPrice,
                option.MaxPrice,
                option.SellerId,
                string.IsNullOrEmpty(option.SortBy) ? "name_price_asc" : option.SortBy,
                (int)option.Page,
                Fb.Model.ConstValue.Marketplace.PageSize,
                transaction);

            var totalCount = await _dbContext.Marketplace.CountListingsAsync(
                itemModelIds,
                option.MinPrice,
                option.MaxPrice,
                option.SellerId,
                transaction);

            await transaction.CommitAsync();

            return new MarketplaceSearchResult
            {
                Listings = listings,
                TotalCount = totalCount
            };
        }
        catch
        {
            await transaction.RollbackAsync();
            throw;
        }
    }

    public async Task<List<ListingWithPurchase>> GetListingsByIdsAsync(
        List<ulong> listingIds,
        uint? buyerId = null)
    {
        var listings = await _dbContext.Marketplace.GetListingsByIdsAsync(listingIds);

        if (!buyerId.HasValue || listings.Count == 0)
        {
            return listings.Select(l => new ListingWithPurchase
            {
                Listing = l,
                Purchase = null
            }).ToList();
        }

        // Get purchase records for the buyer
        var purchases = await _dbContext.Marketplace.GetPurchasesByListingIdsAndBuyerAsync(listingIds, buyerId.Value);

        return listings.Select(l =>
        {
            purchases.TryGetValue(l.Id, out var purchase);
            return new ListingWithPurchase
            {
                Listing = l,
                Purchase = purchase
            };
        }).ToList();
    }
}
