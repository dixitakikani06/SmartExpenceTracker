using System.Text.RegularExpressions;

namespace ExpenseTracker.Core.Parsing;

/// <summary>Maps Indian SMS sender IDs (e.g. "VM-HDFCBK", "AD-SBIUPI-S") to bank names.</summary>
public static partial class BankDirectory
{
    private static readonly (string Code, string Bank)[] SenderCodes =
    [
        ("HDFC", "HDFC Bank"),
        ("SBI", "SBI"),
        ("ICICI", "ICICI Bank"),
        ("AXIS", "Axis Bank"),
        ("KOTAK", "Kotak Bank"),
        ("KMBL", "Kotak Bank"),
        ("PNB", "PNB"),
        ("BOI", "Bank of India"),
        ("BOB", "Bank of Baroda"),
        ("BARODA", "Bank of Baroda"),
        ("YESB", "Yes Bank"),
        ("IDFC", "IDFC First Bank"),
        ("INDUS", "IndusInd Bank"),
        ("CANBNK", "Canara Bank"),
        ("UNIONB", "Union Bank"),
        ("FEDBNK", "Federal Bank"),
        ("AUBANK", "AU Bank"),
        ("PAYTM", "Paytm"),
        ("AMEX", "American Express"),
        ("SCBANK", "Standard Chartered"),
        ("CITI", "Citibank"),
        ("RBL", "RBL Bank"),
        ("IOB", "Indian Overseas Bank"),
        ("CENTBK", "Central Bank of India"),
        ("IDBI", "IDBI Bank"),
        ("JUPITER", "Jupiter"),
        ("FIBANK", "Fi"),
        ("SLICE", "Slice"),
        ("ONECARD", "OneCard"),
    ];

    public static string? FromSenderOrBody(string sender, string body)
    {
        var header = SenderHeader(sender);
        if (header is not null)
        {
            foreach (var (code, bank) in SenderCodes)
            {
                if (header.Contains(code, StringComparison.OrdinalIgnoreCase))
                {
                    return bank;
                }
            }
        }

        var match = BankInBody().Match(body);
        return match.Success ? $"{match.Groups[1].Value.ToUpperInvariant()} Bank" : null;
    }

    /// <summary>"VM-HDFCBK-S" → "HDFCBK"; returns null for phone numbers.</summary>
    private static string? SenderHeader(string sender)
    {
        var parts = sender.Split('-', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        var header = parts.Length >= 2 ? parts[1] : sender;
        return header.Any(char.IsLetter) ? header : null;
    }

    [GeneratedRegex(@"\b(HDFC|SBI|ICICI|Axis|Kotak|PNB|Yes|IDFC|IndusInd|Canara|Federal)\s+Bank\b", RegexOptions.IgnoreCase)]
    private static partial Regex BankInBody();
}
