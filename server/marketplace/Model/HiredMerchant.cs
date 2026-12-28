using Http.Model;

namespace Marketplace.Model;

public enum HiredMerchantStatus : byte
{
    Active = 0,
    Closed = 1,
    Aborted = 2
}

public class HiredMerchant : BaseModel
{
    public ulong Id { get; set; }
    public uint World { get; set; }
    public uint OwnerId { get; set; }
    public string OwnerName { get; set; }
    public uint Map { get; set; }
    public ushort X { get; set; }
    public ushort Y { get; set; }
    public byte Direction { get; set; }
    public ulong Money { get; set; }
    public HiredMerchantStatus Status { get; set; }
    public DateTime ManagedDate { get; set; }
    public DateTime ExpireDate { get; set; }

    // A merchant left alone for the manage time never sells again; the owner can only take things back.
    public bool Locked(DateTime now) => ManagedDate + Fb.Model.ConstValue.HiredMerchant.ManageTime <= now;
}
