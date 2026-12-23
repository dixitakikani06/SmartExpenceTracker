using System.Text.RegularExpressions;

namespace ExpenseTracker.Core.Categorization;

/// <summary>The key a user's category correction is remembered under.</summary>
public static partial class MerchantKey
{
    /// <summary>Prefers the UPI ID (most specific), else the normalized merchant name.</summary>
    public static string? From(string? merchant, string? vpa)
    {
        if (ForVpa(vpa) is { } vpaKey)
        {
            return vpaKey;
        }

        if (string.IsNullOrWhiteSpace(merchant))
        {
            return null;
        }

        var key = NonAlphanumeric().Replace(merchant.ToLowerInvariant(), " ").Trim();
        return key.Length == 0 ? null : MultiSpace().Replace(key, " ");
    }

    /// <summary>A UPI ID compared case-insensitively, ignoring surrounding spaces.</summary>
    public static string? ForVpa(string? vpa) =>
        string.IsNullOrWhiteSpace(vpa) ? null : vpa.Trim().ToLowerInvariant();

    [GeneratedRegex(@"[^a-z0-9@.]+")]
    private static partial Regex NonAlphanumeric();

    [GeneratedRegex(@"\s+")]
    private static partial Regex MultiSpace();
}
