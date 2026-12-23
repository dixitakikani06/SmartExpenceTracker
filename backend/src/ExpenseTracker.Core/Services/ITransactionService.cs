using ExpenseTracker.Core.Contracts;

namespace ExpenseTracker.Core.Services;

/// <summary>The signed-in user's transactions.</summary>
public interface ITransactionService
{
    Task<PagedResult<TransactionDto>> ListAsync(TransactionQuery query, CancellationToken ct);
    Task<TransactionDto?> GetAsync(Guid id, CancellationToken ct);

    /// <returns>Null when the user has no such transaction.</returns>
    Task<UpdateTransactionResult?> UpdateAsync(Guid id, UpdateTransactionRequest request, CancellationToken ct);
}
