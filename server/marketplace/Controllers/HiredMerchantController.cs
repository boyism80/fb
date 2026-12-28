using Fb.Model.EnumValue;
using Http;
using Marketplace.Model;
using Marketplace.Services;
using Microsoft.AspNetCore.Mvc;
using Protocol = fb.protocol.marketplace;
using Request = fb.protocol.marketplace.request;
using Response = fb.protocol.marketplace.response;

namespace Marketplace.Controllers;

[ApiController]
[Route("marketplace/merchant")]
public class HiredMerchantController : ControllerBase
{
    private readonly ILogger<HiredMerchantController> _logger;
    private readonly HiredMerchantService _service;

    public HiredMerchantController(ILogger<HiredMerchantController> logger, HiredMerchantService service)
    {
        _logger = logger;
        _service = service;
    }

    private async Task<uint> Run(Func<Task> action)
    {
        try
        {
            await action();
            return (uint)ErrorCode.None;
        }
        catch (LogicException e)
        {
            _logger.LogWarning("Hired merchant error: {ErrorCode}", e.Error);
            return (uint)e.Error;
        }
        catch (Exception e)
        {
            _logger.LogError(e, "Failed hired merchant request {Path}", Request.Path);
            return (uint)ErrorCode.Unhandled;
        }
    }

    private static HiredMerchant ToModel(uint world, Protocol.Merchant merchant) => new()
    {
        Id = merchant.Id,
        World = world,
        OwnerId = merchant.OwnerId,
        OwnerName = merchant.OwnerName,
        Map = merchant.Map,
        X = merchant.X,
        Y = merchant.Y,
        Direction = merchant.Direction
    };

    private static Protocol.Merchant ToProtocol(HiredMerchant merchant)
    {
        var now = DateTime.UtcNow;
        return new Protocol.Merchant
        {
            Id = merchant.Id,
            OwnerId = merchant.OwnerId,
            OwnerName = merchant.OwnerName,
            Map = merchant.Map,
            X = merchant.X,
            Y = merchant.Y,
            Direction = merchant.Direction,
            Money = merchant.Money,
            Locked = merchant.Locked(now),
            ExpireSeconds = (uint)Math.Max(0, (merchant.ExpireDate - now).TotalSeconds)
        };
    }

    [HttpPost("hire")]
    public async Task<Response.HireMerchant> Hire(Request.HireMerchant request)
    {
        return new Response.HireMerchant
        {
            Error = await Run(() => _service.HireAsync(ToModel(request.World, request.Merchant), DateTimeOffset.FromUnixTimeMilliseconds(request.Deadline).UtcDateTime))
        };
    }

    [HttpPost("abort-hire")]
    public async Task<Response.AbortHireMerchant> AbortHire(Request.AbortHireMerchant request)
    {
        var created = false;
        var error = await Run(async () => created = await _service.AbortHireAsync(ToModel(request.World, request.Merchant)));
        return new Response.AbortHireMerchant { Created = created, Error = error };
    }

    [HttpPost("list")]
    public async Task<Response.GetMerchants> List(Request.GetMerchants request)
    {
        var merchants = new List<Protocol.Merchant>();
        var error = await Run(async () => merchants = (await _service.GetActiveAsync(request.World)).Select(ToProtocol).ToList());
        return new Response.GetMerchants { Merchants = merchants, Error = error };
    }

    [HttpPost("open")]
    public async Task<Response.OpenMerchant> Open(Request.OpenMerchant request)
    {
        Protocol.Merchant opened = null;
        var listings = new List<Protocol.Listing>();
        var error = await Run(async () =>
        {
            var (merchant, rows) = await _service.OpenAsync(request.CharacterId, request.MerchantId);
            opened = ToProtocol(merchant);
            listings = rows.Select(MarketplaceController.ToProtocol).ToList();
        });
        return new Response.OpenMerchant { Merchant = opened, Listings = listings, Error = error };
    }

    [HttpPost("price")]
    public async Task<Response.ManageMerchant> Price(Request.PriceMerchantItem request)
    {
        return new Response.ManageMerchant { Error = await Run(() => _service.SetPriceAsync(request.CharacterId, request.ListingId, request.NewListingId, request.Price)) };
    }

    [HttpPost("withdraw")]
    public async Task<Response.ManageMerchant> Withdraw(Request.WithdrawMerchant request)
    {
        return new Response.ManageMerchant { Error = await Run(() => _service.WithdrawAsync(request.CharacterId, request.MerchantId, request.Money)) };
    }

    [HttpPost("dismiss")]
    public async Task<Response.ManageMerchant> Dismiss(Request.DismissMerchant request)
    {
        return new Response.ManageMerchant { Error = await Run(() => _service.DismissAsync(request.CharacterId, request.MerchantId)) };
    }
}
