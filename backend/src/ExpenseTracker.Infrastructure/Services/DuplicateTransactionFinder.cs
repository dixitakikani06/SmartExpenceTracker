using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Core.Parsing;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace ExpenseTracker.Infrastructure.Services;

/// <summary>Same UPI/bank reference, amount and direction within 3 days → same payment.</summary>
public sealed class DuplicateTransactionFinder(AppDbContext db) : IDuplicateTransactionFinder
{
    private static readonly TimeSpan Window = TimeSpan.FromDays(3);

    public async Task<Transaction?> FindAsync(
        ParsedTransaction parsed, DateTimeOffset receivedAt, IReadOnlyCollection<Transaction> pending, CancellationToken ct)
    {
        if (parsed.ReferenceNumber is null)
        {
            return null;
        }

        var inBatch = pending.FirstOrDefault(t =>
            t.ReferenceNumber == parsed.ReferenceNumber && t.Amount == parsed.Amount && t.Type == parsed.Type);
        if (inBatch is not null)
        {
            return inBatch;
        }

        var from = receivedAt - Window;
        var to = receivedAt + Window;
        return await db.Transactions.FirstOrDefaultAsync(t =>
            t.ReferenceNumber == parsed.ReferenceNumber &&
            t.Amount == parsed.Amount &&
            t.Type == parsed.Type &&
            t.OccurredAt >= from && t.OccurredAt <= to, ct);
    }
}
