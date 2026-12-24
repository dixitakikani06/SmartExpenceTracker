using ExpenseTracker.Core.Domain;
using ExpenseTracker.Core.Parsing;

namespace ExpenseTracker.Core.Abstractions;

/// <summary>Finds the transaction a second SMS about the same payment (bank + UPI app) belongs to.</summary>
public interface IDuplicateTransactionFinder
{
    /// <param name="pending">Transactions created earlier in the same batch, not saved yet.</param>
    Task<Transaction?> FindAsync(
        ParsedTransaction parsed, DateTimeOffset receivedAt, IReadOnlyCollection<Transaction> pending, CancellationToken ct);
}
