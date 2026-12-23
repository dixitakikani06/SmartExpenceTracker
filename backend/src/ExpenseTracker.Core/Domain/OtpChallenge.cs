namespace ExpenseTracker.Core.Domain;

/// <summary>The latest login code sent to a user. One row per user; a new code replaces the old one.</summary>
public class OtpChallenge
{
    public Guid UserId { get; set; }
    public User? User { get; set; }

    /// <summary>HMAC-SHA256 of the code. The code itself is never stored.</summary>
    public required string CodeHash { get; set; }

    public DateTimeOffset SentAt { get; set; }
    public DateTimeOffset ExpiresAt { get; set; }
    public int Attempts { get; set; }

    /// <summary>Start of the current hour-long window that <see cref="SendsInWindow"/> counts.</summary>
    public DateTimeOffset WindowStartedAt { get; set; }
    public int SendsInWindow { get; set; }

    /// <summary>Stops two simultaneous requests from both sending an SMS.</summary>
    public byte[] RowVersion { get; set; } = [];
}
