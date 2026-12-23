namespace ExpenseTracker.Core.Domain;

/// <summary>
/// A category the user chose for a merchant or UPI ID. Applied to every future
/// transaction with the same key, so the app learns from corrections.
/// </summary>
public class MerchantCategoryRule : IUserOwned
{
    public int Id { get; set; }
    public Guid UserId { get; set; }

    /// <summary>Normalized merchant name or VPA (lower-case, see <see cref="Categorization.MerchantKey"/>).</summary>
    public required string MatchKey { get; set; }

    public required string Category { get; set; }
    public DateTimeOffset CreatedAt { get; set; } = DateTimeOffset.UtcNow;
    public DateTimeOffset UpdatedAt { get; set; } = DateTimeOffset.UtcNow;
}
