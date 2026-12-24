using ExpenseTracker.Core.Contracts;

namespace ExpenseTracker.Core.Services;

/// <summary>Turns SMS uploaded by the phone into the signed-in user's transactions.</summary>
public interface ISmsIngestionService
{
    Task<SmsBatchResult> IngestAsync(SmsBatchRequest request, CancellationToken ct);
}
