namespace ExpenseTracker.Core.Domain;

/// <summary>
/// An SMS exactly as the phone sent it. Kept so transactions can be re-parsed
/// when the parser improves, and so every transaction can be traced to its source.
/// </summary>
public class RawSms : IUserOwned
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public required string DeviceId { get; set; }
    public required string Sender { get; set; }
    public required string Body { get; set; }
    public DateTimeOffset ReceivedAt { get; set; }

    /// <summary>SHA-256 of sender + body + timestamp; unique per user, so re-syncing never duplicates.</summary>
    public required string ContentHash { get; set; }

    public DateTimeOffset IngestedAt { get; set; } = DateTimeOffset.UtcNow;
    public SmsParseStatus Status { get; set; }

    public Guid? TransactionId { get; set; }
    public Transaction? Transaction { get; set; }
}
