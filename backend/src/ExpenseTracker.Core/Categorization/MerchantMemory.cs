using ExpenseTracker.Core.Parsing;

namespace ExpenseTracker.Core.Categorization;

/// <summary>What one user has taught the app: names for UPI IDs and categories for merchants.</summary>
public sealed class MerchantMemory(
    IReadOnlyDictionary<string, string> namesByVpa,
    IReadOnlyDictionary<string, string> categoryRules)
{
    /// <summary>Categories keyed by <see cref="MerchantKey"/>.</summary>
    public IReadOnlyDictionary<string, string> CategoryRules { get; } = categoryRules;

    /// <summary>
    /// Uses the user's name for the UPI ID instead of the parser's guess, which is
    /// usually just the readable part of the UPI ID.
    /// </summary>
    public ParsedTransaction ApplyNames(ParsedTransaction parsed) =>
        MerchantKey.ForVpa(parsed.CounterpartyVpa) is { } vpa && namesByVpa.TryGetValue(vpa, out var name)
            ? parsed with { Merchant = name }
            : parsed;
}
