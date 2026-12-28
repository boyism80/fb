using System.Data;
using Fb.Model;
using Fb.Model.EnumValue;
using fb.protocol.marketplace;
using Http;
using Http.Extension;
using Http.Service;
using Marketplace.Extension;
using Marketplace.Model;
using MySqlConnector;
using Const = Fb.Model.ConstValue.HiredMerchant;
using Text = Fb.Model.ConstValue.String;

namespace Marketplace.Services;

// Every change locks the merchant row before its listings, so sales, withdrawals and closing never interleave.
public class HiredMerchantService
{
    // A character holds at most this much money, so a merchant never collects more than one parcel can return.
    public const ulong MoneyLimit = uint.MaxValue;

    private const int ExpireBatchSize = 100;

    private readonly MarketplaceParcelBackgroundService _parcelSender;
    private readonly Marketplace.Service.DbContext _dbContext;
    private readonly LogService _logService;

    public HiredMerchantService(
        MarketplaceParcelBackgroundService parcelSender,
        Marketplace.Service.DbContext dbContext,
        LogService logService)
    {
        _parcelSender = parcelSender;
        _dbContext = dbContext;
        _logService = logService;
    }

    private async Task<T> TransactionAsync<T>(Func<IDbTransaction, Task<T>> action)
    {
        await using var conn = _dbContext.GetUnifiedConnection();
        await conn.OpenAsync();
        await using var transaction = await conn.BeginTransactionAsync(IsolationLevel.ReadCommitted);
        var result = await action(transaction);
        await transaction.CommitAsync();
        return result;
    }

    public async Task HireAsync(HiredMerchant merchant, DateTime deadline)
    {
        var now = DateTime.UtcNow;
        if (now > deadline)
        {
            throw new LogicException(ErrorCode.MarketplaceRequestExpired);
        }

        merchant.Status = HiredMerchantStatus.Active;
        merchant.ManagedDate = now;
        merchant.ExpireDate = now + Const.Duration;
        try
        {
            await TransactionAsync(async transaction =>
            {
                await _dbContext.HiredMerchant.CreateAsync(merchant, transaction);
                return true;
            });
        }
        catch (MySqlException e) when (e.ErrorCode == MySqlErrorCode.DuplicateKeyEntry)
        {
            throw new LogicException(ErrorCode.HiredMerchantAlreadyExists);
        }

        await _logService.WriteAsync("hired_merchant_hire", new { character_id = merchant.OwnerId, merchant_id = merchant.Id, map = merchant.Map, x = merchant.X, y = merchant.Y });
    }

    // A merchant that is not found gets an aborted tombstone, so a late hire request fails on the primary key.
    public async Task<bool> AbortHireAsync(HiredMerchant merchant)
    {
        try
        {
            return await TransactionAsync(async transaction =>
            {
                var found = await _dbContext.HiredMerchant.GetForUpdateAsync(merchant.Id, transaction);
                if (found != null)
                {
                    return found.Status != HiredMerchantStatus.Aborted;
                }

                merchant.Status = HiredMerchantStatus.Aborted;
                merchant.ManagedDate = merchant.ExpireDate = DateTime.UtcNow;
                await _dbContext.HiredMerchant.CreateAsync(merchant, transaction);
                return false;
            });
        }
        catch (MySqlException e) when (e.ErrorCode == MySqlErrorCode.DuplicateKeyEntry)
        {
            // The hire landed between the read and the insert; the game asks again.
            throw new LogicException(ErrorCode.Unhandled);
        }
    }

    public Task<List<HiredMerchant>> GetActiveAsync(uint world) => _dbContext.HiredMerchant.GetActiveAsync(world);

    public async Task<(HiredMerchant Merchant, List<MarketplaceListing> Listings)> OpenAsync(uint characterId, ulong merchantId)
    {
        return await TransactionAsync(async transaction =>
        {
            var merchant = await LockActiveAsync(merchantId, transaction);
            if (merchant.OwnerId == characterId)
            {
                await TouchAsync(merchant, transaction);
            }

            return (merchant, await _dbContext.HiredMerchant.GetListingsForUpdateAsync(merchantId, transaction));
        });
    }

    // Locks the merchant for a new listing and checks that it can take one more.
    public async Task<HiredMerchant> LockForListingAsync(uint characterId, ulong merchantId, IDbTransaction transaction)
    {
        var merchant = await LockOwnedAsync(characterId, merchantId, transaction);
        if (merchant.Locked(DateTime.UtcNow))
        {
            throw new LogicException(ErrorCode.HiredMerchantLocked);
        }

        var listings = await _dbContext.HiredMerchant.GetListingsForUpdateAsync(merchantId, transaction);
        if (listings.Count >= Const.Cells)
        {
            throw new LogicException(ErrorCode.MarketplaceListingLimitExceeded);
        }

        await TouchAsync(merchant, transaction);
        return merchant;
    }

    // A new price moves the item to a new listing id, so a buyer who saw the old price can never pay another one.
    public async Task SetPriceAsync(uint characterId, ulong listingId, ulong newListingId, ulong price)
    {
        if (price == 0 || price > MoneyLimit)
        {
            throw new LogicException(ErrorCode.MarketplaceInvalidPrice);
        }

        var merchantId = (await _dbContext.Marketplace.GetListingByIdAsync(listingId))?.MerchantId
            ?? throw new LogicException(ErrorCode.MarketplaceListingNotFound);
        await TransactionAsync(async transaction =>
        {
            var merchant = await LockOwnedAsync(characterId, merchantId, transaction);
            if (merchant.Locked(DateTime.UtcNow))
            {
                throw new LogicException(ErrorCode.HiredMerchantLocked);
            }

            var listing = await _dbContext.Marketplace.GetListingByIdForUpdateAsync(listingId, transaction)
                ?? throw new LogicException(ErrorCode.MarketplaceListingNotFound);
            await _dbContext.Marketplace.UpdateListingStatusAsync(listing.Id, ListingState.CANCELLED, transaction);
            await _dbContext.Marketplace.CreateListingAsync(
                newListingId,
                listing.World,
                listing.SellerId,
                listing.ItemModel,
                listing.RemainingCount,
                listing.ItemDurability,
                listing.ItemCustomName,
                listing.ItemUid,
                price,
                listing.ExpireDate,
                merchantId,
                transaction);
            await TouchAsync(merchant, transaction);
            return true;
        });

        await _logService.WriteAsync("hired_merchant_price", new { character_id = characterId, merchant_id = merchantId, listing_id = listingId, new_listing_id = newListingId, price });
    }

    public async Task WithdrawAsync(uint characterId, ulong merchantId, ulong money)
    {
        await TransactionAsync(async transaction =>
        {
            var merchant = await LockOwnedAsync(characterId, merchantId, transaction);
            if (money == 0 || money > merchant.Money)
            {
                throw new LogicException(ErrorCode.MarketplaceInsufficientFunds);
            }

            merchant.Money -= money;
            await _dbContext.HiredMerchant.SaveAsync(merchant, transaction);
            await TouchAsync(merchant, transaction);
            await _dbContext.MarketplaceParcel.CreateAsync(MoneyParcel(merchant, money, $"marketplace:merchant:{Guid.NewGuid():N}"), transaction);
            return true;
        });

        _parcelSender.Wake();
        await _logService.WriteAsync("hired_merchant_withdraw", new { character_id = characterId, merchant_id = merchantId, money });
    }

    public async Task DismissAsync(uint characterId, ulong merchantId)
    {
        await TransactionAsync(async transaction =>
        {
            await CloseAsync(await LockOwnedAsync(characterId, merchantId, transaction), transaction);
            return true;
        });

        _parcelSender.Wake();
        await _logService.WriteAsync("hired_merchant_dismiss", new { character_id = characterId, merchant_id = merchantId });
    }

    public async Task ExpireAsync()
    {
        foreach (var id in await _dbContext.HiredMerchant.GetExpiredIdsAsync(ExpireBatchSize))
        {
            var closed = await TransactionAsync(async transaction =>
            {
                var merchant = await _dbContext.HiredMerchant.GetForUpdateAsync(id, transaction);
                if (merchant.Status != HiredMerchantStatus.Active)
                {
                    return false;
                }

                await CloseAsync(merchant, transaction);
                return true;
            });

            if (closed)
            {
                _parcelSender.Wake();
                await _logService.WriteAsync("hired_merchant_expire", new { merchant_id = id });
            }
        }
    }

    // Locks the merchant of a sale. The money reaches it in PayAsync, inside the same transaction.
    public async Task<HiredMerchant> LockForSaleAsync(ulong merchantId, IDbTransaction transaction)
    {
        var merchant = await LockActiveAsync(merchantId, transaction);
        if (merchant.Locked(DateTime.UtcNow))
        {
            throw new LogicException(ErrorCode.HiredMerchantLocked);
        }

        return merchant;
    }

    public async Task PayAsync(HiredMerchant merchant, ulong price, IDbTransaction transaction)
    {
        var money = price - (ulong)(price * Const.Fee);
        if (money > MoneyLimit - Math.Min(merchant.Money, MoneyLimit))
        {
            throw new LogicException(ErrorCode.MarketplaceListingNotFound);
        }

        merchant.Money += money;
        await _dbContext.HiredMerchant.SaveAsync(merchant, transaction);
    }

    public static MarketplaceParcel ItemParcel(MarketplaceListing listing)
    {
        var name = Table.Item.TryGetValue(listing.ItemModel, out var model) ? model.Name : "unknown item name";
        return new MarketplaceParcel
        {
            ExternalRef = $"marketplace:cancel:{listing.Id}",
            World = listing.World,
            User = listing.SellerId,
            Title = Text.MessageHiredMerchantReturnTitle,
            Message = string.Format(Text.MessageHiredMerchantReturnMessage.ToCSharpFormat(), name, listing.RemainingCount),
            Attachments =
            [
                new Fb.Model.Dsl.Item
                {
                    Id = listing.ItemModel,
                    Count = listing.RemainingCount,
                    Durability = listing.ItemDurability,
                    CustomName = listing.ItemCustomName,
                    Percent = 100.0,
                    Uid = listing.ItemUid
                }.ToDSL()
            ]
        };
    }

    private static MarketplaceParcel MoneyParcel(HiredMerchant merchant, ulong money, string externalRef)
    {
        return new MarketplaceParcel
        {
            ExternalRef = externalRef,
            World = merchant.World,
            User = merchant.OwnerId,
            Title = Text.MessageHiredMerchantMoneyTitle,
            Message = string.Format(Text.MessageHiredMerchantMoneyMessage.ToCSharpFormat(), money),
            Attachments = [new Fb.Model.Dsl.Money { Value = money }.ToDSL()]
        };
    }

    // Everything left goes to the owner's storage box in the transaction that closes the merchant.
    private async Task CloseAsync(HiredMerchant merchant, IDbTransaction transaction)
    {
        foreach (var listing in await _dbContext.HiredMerchant.GetListingsForUpdateAsync(merchant.Id, transaction))
        {
            await _dbContext.Marketplace.UpdateListingStatusAsync(listing.Id, ListingState.CANCELLED, transaction);
            await _dbContext.MarketplaceParcel.CreateAsync(ItemParcel(listing), transaction);
        }

        if (merchant.Money > 0)
        {
            await _dbContext.MarketplaceParcel.CreateAsync(MoneyParcel(merchant, merchant.Money, $"marketplace:merchant:{merchant.Id}"), transaction);
        }

        merchant.Money = 0;
        merchant.Status = HiredMerchantStatus.Closed;
        await _dbContext.HiredMerchant.SaveAsync(merchant, transaction);
    }

    private async Task<HiredMerchant> LockActiveAsync(ulong merchantId, IDbTransaction transaction)
    {
        var merchant = await _dbContext.HiredMerchant.GetForUpdateAsync(merchantId, transaction);
        if (merchant == null || merchant.Status != HiredMerchantStatus.Active || merchant.ExpireDate <= DateTime.UtcNow)
        {
            throw new LogicException(ErrorCode.HiredMerchantNotFound);
        }

        return merchant;
    }

    private async Task<HiredMerchant> LockOwnedAsync(uint characterId, ulong merchantId, IDbTransaction transaction)
    {
        var merchant = await LockActiveAsync(merchantId, transaction);
        return merchant.OwnerId == characterId ? merchant : throw new LogicException(ErrorCode.MarketplaceNotListingOwner);
    }

    // Managing restarts the manage time, but a merchant that is already locked stays locked.
    private async Task TouchAsync(HiredMerchant merchant, IDbTransaction transaction)
    {
        var now = DateTime.UtcNow;
        if (merchant.Locked(now))
        {
            return;
        }

        merchant.ManagedDate = now;
        await _dbContext.HiredMerchant.SaveAsync(merchant, transaction);
    }
}
