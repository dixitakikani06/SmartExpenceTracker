using System.Security.Cryptography;
using System.Text;

namespace ExpenseTracker.Core.Parsing;

/// <summary>Identifies an SMS, so re-syncing the same message is recognised.</summary>
public static class SmsContentHash
{
    public static string Compute(string sender, string body, DateTimeOffset receivedAt)
    {
        // Minute precision: some phones report the same SMS with different milliseconds.
        var minute = receivedAt.ToUniversalTime().ToString("yyyyMMddHHmm");
        var bytes = SHA256.HashData(Encoding.UTF8.GetBytes($"{sender.Trim()}\n{body}\n{minute}"));
        return Convert.ToHexStringLower(bytes);
    }
}
