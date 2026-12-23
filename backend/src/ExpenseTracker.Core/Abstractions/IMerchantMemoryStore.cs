using ExpenseTracker.Core.Categorization;

namespace ExpenseTracker.Core.Abstractions;

/// <summary>
/// Keeps the signed-in user's merchant names and category rules. The Remember methods
/// only stage changes; they are saved with the caller's unit of work.
/// </summary>
public interface IMerchantMemoryStore
{
    Task<MerchantMemory> LoadAsync(CancellationToken ct);

    Task RememberNameAsync(string vpa, string name, CancellationToken ct);

    /// <param name="matchKey">A <see cref="MerchantKey"/>.</param>
    Task RememberCategoryAsync(string matchKey, string category, CancellationToken ct);
}
