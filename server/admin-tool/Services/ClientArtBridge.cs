using Microsoft.JSInterop;

namespace AdminTool.Services
{
    public sealed class ClientArtBridge : IAsyncDisposable
    {
        private readonly ClientArtService _clientArt;
        private readonly IJSObjectReference _module;
        private readonly DotNetObjectReference<ClientArtBridge> _self;

        private ClientArtBridge(ClientArtService clientArt, IJSObjectReference module)
        {
            _clientArt = clientArt;
            _module = module;
            _self = DotNetObjectReference.Create(this);
        }

        public DotNetObjectReference<ClientArtBridge> Self => _self;

        public static async Task<ClientArtBridge> CreateAsync(IJSRuntime js, ClientArtService clientArt)
        {
            var module = await js.InvokeAsync<IJSObjectReference>("import", "./js/client-art.js");
            return new ClientArtBridge(clientArt, module);
        }

        [JSInvokable]
        public async Task<bool> SendPack(string name)
        {
            if (_clientArt.OpenPack(name) is not { } pack)
            {
                return false;
            }

            await _module.InvokeVoidAsync("receivePack", name, new DotNetStreamReference(pack));
            return true;
        }

        public async ValueTask DisposeAsync()
        {
            _self.Dispose();
            try
            {
                await _module.DisposeAsync();
            }
            catch (JSDisconnectedException)
            {
            }
        }
    }
}
