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
    /// <summary>The transaction's title. Null or blank leaves it unchanged.</summary>
    [StringLength(100)]
    public string? Merchant { get; init; }

    [StringLength(50)]
    public string? Category { get; init; }

    [StringLength(500)]
    public string? Note { get; init; }

    /// <summary>
    /// Remember the category (and, for a UPI ID, the name) for this merchant, and apply
    /// them to its other transactions and to new SMS.
    /// </summary>
    public bool ApplyToMerchant { get; init; } = true;
}

public sealed record UpdateTransactionResult(TransactionDto Transaction, int OtherTransactionsUpdated);
