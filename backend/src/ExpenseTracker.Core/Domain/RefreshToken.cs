namespace ExpenseTracker.Core.Domain;

/// <summary>
/// One refresh token. Each is used once and then replaced by another in the same
/// family, so a family is one signed-in device.
/// </summary>
public class RefreshToken
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public User? User { get; set; }
    public Guid FamilyId { get; set; }

    /// <summary>SHA-256 of the token. The raw value exists only on the phone.</summary>
    public required string TokenHash { get; set; }

    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset ExpiresAt { get; set; }

    /// <summary>When it was used, or its session ended.</summary>
    public DateTimeOffset? RevokedAt { get; set; }
}
