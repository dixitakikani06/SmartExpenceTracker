using ExpenseTracker.Core.Common;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;

namespace ExpenseTracker.Core.Services;

/// <summary>Signed-in devices and their single-use refresh tokens.</summary>
public interface ISessionService
{
    Task<AuthTokensDto> StartAsync(User user, CancellationToken ct);
    Task<Result<AuthTokensDto>> RefreshAsync(string refreshToken, CancellationToken ct);
    Task EndAsync(string refreshToken, CancellationToken ct);
}
