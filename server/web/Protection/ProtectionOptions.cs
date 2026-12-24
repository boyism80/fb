namespace Web.Protection
{
    public class ProtectionOptions
    {
        public const string Section = "Protection";

        public int? HealthPort { get; set; }
        public string[] TrustedProxies { get; set; } = [];

        public int MaxConnections { get; set; } = 2000;
        public int MaxConnectionsPerClient { get; set; } = 100;
        public int MaxRequests { get; set; } = 256;
        public int MaxRequestsPerClient { get; set; } = 32;
        public int RequestBurstPerClient { get; set; } = 200;
        public int RequestsPerSecondPerClient { get; set; } = 20;

        public int BoardRequestsPerMinute { get; set; } = 120;
        public int ProfileRequestsPerMinute { get; set; } = 30;
        public int ChecksPerTicket { get; set; } = 10;
        public int CheckFailuresPerClient { get; set; } = 10;
        public int CheckFailuresPerAccount { get; set; } = 50;
        public int JoinAttemptsPerTicket { get; set; } = 20;
        public int JoinsPerTicket { get; set; } = 3;
        public int JoinsPerClientPerDay { get; set; } = 20;
    }
}
