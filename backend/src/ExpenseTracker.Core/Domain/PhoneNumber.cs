using System.Text.RegularExpressions;

namespace ExpenseTracker.Core.Domain;

public static partial class PhoneNumber
{
    /// <summary>"+91 98765-43210" → "+919876543210". Null when it is not a full international number.</summary>
    public static string? Normalize(string? input)
    {
        if (input is null)
        {
            return null;
        }

        var compact = Separators().Replace(input, "");
        if (!E164().IsMatch(compact))
        {
            return null;
        }

        return compact.StartsWith("+91", StringComparison.Ordinal) && !IndianMobile().IsMatch(compact) ? null : compact;
    }

    /// <summary>For logs: "+919876543210" → "********3210".</summary>
    public static string Mask(string phoneNumber) =>
        phoneNumber.Length <= 4 ? "****" : "********" + phoneNumber[^4..];

    [GeneratedRegex(@"[\s().-]")]
    private static partial Regex Separators();

    [GeneratedRegex(@"^\+[1-9][0-9]{7,14}\z")]
    private static partial Regex E164();

    [GeneratedRegex(@"^\+91[6-9][0-9]{9}\z")]
    private static partial Regex IndianMobile();
}
