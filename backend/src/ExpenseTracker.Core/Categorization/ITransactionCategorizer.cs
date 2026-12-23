using ExpenseTracker.Core.Domain;
using ExpenseTracker.Core.Parsing;

namespace ExpenseTracker.Core.Categorization;

public sealed record CategoryResult(string Category, CategorySource Source);

public interface ITransactionCategorizer
{
    /// <param name="userRules">The user's remembered corrections, keyed by <see cref="MerchantKey"/>.</param>
    CategoryResult Categorize(ParsedTransaction parsed, string smsBody, IReadOnlyDictionary<string, string> userRules);
}
