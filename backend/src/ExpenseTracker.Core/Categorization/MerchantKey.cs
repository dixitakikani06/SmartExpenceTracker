using System.Text.RegularExpressions;

namespace ExpenseTracker.Core.Categorization;

/// <summary>The key a user's category correction is remembered under.</summary>
public static partial class MerchantKey
{
    /// <summary>Prefers the UPI ID (most specific), else the normalized merchant name.</summary>
    public static string? From(string? merchant, string? vpa)
    {
        if (!string.IsNullOrWhiteSpace(vpa))
        {
            return vpa.Trim().ToLowerInvariant();
        }

        if (string.IsNullOrWhiteSpace(merchant))
        {
            return null;
        }

        var key = NonAlphanumeric().Replace(merchant.ToLowerInvariant(), " ").Trim();
        return key.Length == 0 ? null : MultiSpace().Replace(key, " ");
    }

    [GeneratedRegex(@"[^a-z0-9@.]+")]
    private static partial Regex NonAlphanumeric();

    [GeneratedRegex(@"\s+")]
    private static partial Regex MultiSpace();
}
