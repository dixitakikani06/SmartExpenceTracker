using System.ComponentModel.DataAnnotations;
using ExpenseTracker.Core.Domain;

namespace ExpenseTracker.Core.Contracts;

public sealed record TransactionDto(
    Guid Id,
    decimal Amount,
    string Currency,
    TransactionType Type,
    PaymentChannel Channel,
    DateTimeOffset OccurredAt,
    string? Merchant,
    string? CounterpartyVpa,
    string? Bank,
    string? AccountLast4,
    string? ReferenceNumber,
    decimal? AvailableBalance,
    string Category,
    CategorySource CategorySource,
    string? Note)
{
    public static TransactionDto From(Transaction t) => new(
        t.Id, t.Amount, t.Currency, t.Type, t.Channel, t.OccurredAt, t.Merchant, t.CounterpartyVpa,
        t.Bank, t.AccountLast4, t.ReferenceNumber, t.AvailableBalance, t.Category, t.CategorySource, t.Note);
}

public sealed record TransactionQuery
{
    public DateOnly? From { get; init; }
    public DateOnly? To { get; init; }
    public TransactionType? Type { get; init; }
    public string? Category { get; init; }

    [StringLength(100)]
    public string? Search { get; init; }

    [Range(1, int.MaxValue)]
    public int Page { get; init; } = 1;

    [Range(1, 100)]
    public int PageSize { get; init; } = 30;
}

public sealed record PagedResult<T>(IReadOnlyList<T> Items, int Page, int PageSize, int TotalCount);

public sealed record UpdateTransactionRequest
{
    [StringLength(50)]
    public string? Category { get; init; }

    [StringLength(500)]
    public string? Note { get; init; }

    /// <summary>Remember this category for the merchant and re-categorize its other transactions.</summary>
    public bool ApplyToMerchant { get; init; } = true;
}

public sealed record UpdateTransactionResult(TransactionDto Transaction, int OtherTransactionsUpdated);
