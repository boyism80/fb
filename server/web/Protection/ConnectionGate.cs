using Microsoft.AspNetCore.Connections;
using Microsoft.Extensions.Options;
using System.Collections.Concurrent;
using System.Net;

namespace Web.Protection
{
    public class ConnectionGate
    {
        private readonly ConcurrentDictionary<IPAddress, int> _connections = new();
        private readonly List<System.Net.IPNetwork> _proxies;
        private readonly int _limit;
        private readonly RejectionLog _rejections;

        public ConnectionGate(IOptions<ProtectionOptions> options, RejectionLog rejections)
        {
            _proxies = options.Value.TrustedProxies.Select(System.Net.IPNetwork.Parse).ToList();
            _limit = options.Value.MaxConnectionsPerClient;
            _rejections = rejections;
        }

        public async Task RunAsync(ConnectionContext connection, ConnectionDelegate next)
        {
            var address = ClientAddress.Subscriber((connection.RemoteEndPoint as IPEndPoint)?.Address);
            if (_proxies.Any(x => x.Contains(address)))
            {
                await next(connection);
                return;
            }

            var count = _connections.AddOrUpdate(address, 1, (_, current) => current + 1);
            try
            {
                if (count > _limit)
                {
                    _rejections.Add("connections", address.ToString());
                    connection.Abort();
                }
                else
                {
                    await next(connection);
                }
            }
            finally
            {
                Release(address);
            }
        }

        private void Release(IPAddress address)
        {
            while (true)
            {
                var current = _connections[address];
                var released = current == 1 ?
                    _connections.TryRemove(new KeyValuePair<IPAddress, int>(address, current)) :
                    _connections.TryUpdate(address, current - 1, current);
                if (released)
                {
                    return;
                }
            }
        }
    }
}
