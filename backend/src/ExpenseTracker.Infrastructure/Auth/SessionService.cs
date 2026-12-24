using System.Security.Cryptography;
using System.Text;
using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Common;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Core.Services;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace ExpenseTracker.Infrastructure.Auth;

/// <summary>
/// Signed-in devices. Refresh tokens are single-use: presenting a used one means it
/// was copied, so that device's whole session is ended.
/// </summary>
public sealed class SessionService(
    AppDbContext db,
    IAccessTokenIssuer accessTokens,
    IOptions<LoginSessionOptions> options,
    TimeProvider clock,
    ILogger<SessionService> logger) : ISessionService
{
    private static readonly Error SessionOver = new(ErrorKind.Unauthorized, "Your session has ended. Please sign in again.");

    public async Task<AuthTokensDto> StartAsync(User user, CancellationToken ct)
    {
        var now = clock.GetUtcNow();
        await db.RefreshTokens.Where(t => t.UserId == user.Id && t.ExpiresAt <= now).ExecuteDeleteAsync(ct);
        return await IssueAsync(user, Guid.NewGuid(), ct);
    }

    public async Task<Result<AuthTokensDto>> RefreshAsync(string refreshToken, CancellationToken ct)
    {
        var now = clock.GetUtcNow();
        var hash = Hash(refreshToken);
        var token = await db.RefreshTokens.AsNoTracking().Include(t => t.User).FirstOrDefaultAsync(t => t.TokenHash == hash, ct);

        if (token is null || token.ExpiresAt <= now)
        {
            return SessionOver;
        }

        if (token.RevokedAt is not null || token.User is not { IsActive: true } user)
        {
            logger.LogWarning("Refused a used refresh token or inactive user {UserId}; ending session {FamilyId}", token.UserId, token.FamilyId);
            await RevokeFamilyAsync(token.FamilyId, now, ct);
            return SessionOver;
        }

        // The old token is used up and the new one saved together, or neither.
        // Run through the execution strategy so the whole transaction is retried if the database drops the connection.
        return await db.Database.CreateExecutionStrategy().ExecuteAsync(async Task<Result<AuthTokensDto>> () =>
        {
            db.ChangeTracker.Clear();
            await using var tx = await db.Database.BeginTransactionAsync(ct);
            var claimed = await db.RefreshTokens
                .Where(t => t.Id == token.Id && t.RevokedAt == null)
                .ExecuteUpdateAsync(s => s.SetProperty(t => t.RevokedAt, now), ct);
            if (claimed == 0)
            {
                return SessionOver;
            }

            var tokens = await IssueAsync(user, token.FamilyId, ct);
            await tx.CommitAsync(ct);
            return tokens;
        });
    }

    public async Task EndAsync(string refreshToken, CancellationToken ct)
    {
        var hash = Hash(refreshToken);
        var family = await db.RefreshTokens.Where(t => t.TokenHash == hash).Select(t => (Guid?)t.FamilyId).FirstOrDefaultAsync(ct);
        if (family is { } id)
        {
            await RevokeFamilyAsync(id, clock.GetUtcNow(), ct);
        }
    }

    private async Task<AuthTokensDto> IssueAsync(User user, Guid familyId, CancellationToken ct)
    {
        var now = clock.GetUtcNow();
        var raw = Convert.ToBase64String(RandomNumberGenerator.GetBytes(64));
        var stored = new RefreshToken
        {
            UserId = user.Id,
            FamilyId = familyId,
            TokenHash = Hash(raw),
            CreatedAt = now,
            ExpiresAt = now.AddDays(options.Value.RefreshTokenDays),
        };
        db.RefreshTokens.Add(stored);
        await db.SaveChangesAsync(ct);

        var access = accessTokens.Issue(user);
        return new AuthTokensDto(access.Value, access.ExpiresAt, raw, stored.ExpiresAt);
    }

    private Task<int> RevokeFamilyAsync(Guid familyId, DateTimeOffset now, CancellationToken ct) =>
        db.RefreshTokens
            .Where(t => t.FamilyId == familyId && t.RevokedAt == null)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.RevokedAt, now), ct);

    private static string Hash(string token) => Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(token)));
}
