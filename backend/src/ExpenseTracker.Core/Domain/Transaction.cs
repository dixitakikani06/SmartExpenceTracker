namespace ExpenseTracker.Core.Domain;

public class Transaction : IUserOwned
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }

    public decimal Amount { get; set; }
    public string Currency { get; set; } = "INR";
    public TransactionType Type { get; set; }
    public PaymentChannel Channel { get; set; }
    public DateTimeOffset OccurredAt { get; set; }

    /// <summary>Cleaned, display-ready payee/payer name, e.g. "DMART AVENUE".</summary>
    public string? Merchant { get; set; }

    /// <summary>UPI ID of the other party, e.g. "dmart@ybl", when the SMS includes one.</summary>
    public string? CounterpartyVpa { get; set; }

    public string? Bank { get; set; }
    public string? AccountLast4 { get; set; }
    public string? ReferenceNumber { get; set; }
    public decimal? AvailableBalance { get; set; }

    public required string Category { get; set; }
    public CategorySource CategorySource { get; set; }
    public string? Note { get; set; }

    public DateTimeOffset CreatedAt { get; set; } = DateTimeOffset.UtcNow;
    public DateTimeOffset UpdatedAt { get; set; } = DateTimeOffset.UtcNow;

    public List<RawSms> SourceMessages { get; set; } = [];
}
