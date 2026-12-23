using System.Net;
using System.Net.Sockets;

namespace Web.Protection
{
    public static class ClientAddress
    {
        private const int Ipv6SubscriberBytes = 8;

        public static IPAddress Subscriber(IPAddress address)
        {
            if (address == null)
            {
                return IPAddress.None;
            }

            if (address.IsIPv4MappedToIPv6)
            {
                return address.MapToIPv4();
            }

            if (address.AddressFamily != AddressFamily.InterNetworkV6 || IPAddress.IsLoopback(address))
            {
                return address;
            }

            var bytes = address.GetAddressBytes();
            Array.Clear(bytes, Ipv6SubscriberBytes, bytes.Length - Ipv6SubscriberBytes);
            return new IPAddress(bytes);
        }

        public static string Of(HttpContext context)
        {
            return Subscriber(context.Connection.RemoteIpAddress).ToString();
        }
    }
}
