namespace ExpenseTracker.Core.Domain;

/// <summary>
/// The name a user gave a UPI ID. New SMS for that UPI ID get this name, so the
/// user's category rule for the name applies to them as they arrive.
/// </summary>
public class MerchantAlias : IUserOwned
{
    public int Id { get; set; }
    public Guid UserId { get; set; }

    /// <summary>Trimmed, lower-case UPI ID (see <see cref="Categorization.MerchantKey.ForVpa"/>).</summary>
    public required string VpaKey { get; set; }

    public required string Name { get; set; }
    public DateTimeOffset CreatedAt { get; set; } = DateTimeOffset.UtcNow;
    public DateTimeOffset UpdatedAt { get; set; } = DateTimeOffset.UtcNow;
}
