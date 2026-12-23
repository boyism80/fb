namespace Web.Protection
{
    public class RejectionLog : BackgroundService
    {
        private const int MaxEntries = 10000;
        private const int ReportedEntries = 5;
        private static readonly TimeSpan Interval = TimeSpan.FromMinutes(1);

        private readonly object _lock = new();
        private readonly ILogger<RejectionLog> _logger;
        private Dictionary<(string Reason, string Client), int> _counts = new();
        private int _total;

        public RejectionLog(ILogger<RejectionLog> logger)
        {
            _logger = logger;
        }

        public void Add(string reason, string client)
        {
            var key = (reason, client);
            lock (_lock)
            {
                _total++;
                if (_counts.TryGetValue(key, out var count))
                {
                    _counts[key] = count + 1;
                }
                else if (_counts.Count < MaxEntries)
                {
                    _counts[key] = 1;
                }
            }
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            using var timer = new PeriodicTimer(Interval);
            while (await timer.WaitForNextTickAsync(stoppingToken))
            {
                Report();
            }
        }

        private void Report()
        {
            Dictionary<(string Reason, string Client), int> counts;
            int total;
            lock (_lock)
            {
                (counts, _counts) = (_counts, new());
                (total, _total) = (_total, 0);
            }

            if (total == 0)
            {
                return;
            }

            var top = counts.OrderByDescending(x => x.Value).Take(ReportedEntries).Select(x => $"{x.Key.Client} {x.Key.Reason} {x.Value}");
            _logger.LogWarning("Rejected {Total} requests from {Clients} sources in the last minute: {Top}", total, counts.Count, string.Join(", ", top));
        }
    }
}
