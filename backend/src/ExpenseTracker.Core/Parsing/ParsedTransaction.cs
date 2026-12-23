using ExpenseTracker.Core.Domain;

namespace ExpenseTracker.Core.Parsing;

/// <summary>What the parser could read out of one bank / UPI SMS.</summary>
public sealed record ParsedTransaction
{
    public required decimal Amount { get; init; }
    public required TransactionType Type { get; init; }
    public PaymentChannel Channel { get; init; }
    public string? Merchant { get; init; }
    public string? CounterpartyVpa { get; init; }
    public string? Bank { get; init; }
    public string? AccountLast4 { get; init; }
    public string? ReferenceNumber { get; init; }
    public decimal? AvailableBalance { get; init; }
}
