using System.Security.Cryptography;
using System.Text;
using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Common;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace ExpenseTracker.Infrastructure.Auth;

public interface IOtpService
{
    /// <summary>Creates a code for the user and texts it, unless one was sent too recently.</summary>
    Task<Result<SendOtpResponse>> SendAsync(User user, CancellationToken ct);

    /// <summary>Checks a code and uses it up.</summary>
    /// <returns>Null when the code was right.</returns>
    Task<Error?> VerifyAsync(Guid userId, string code, CancellationToken ct);
}

public sealed class OtpService(
    AppDbContext db,
    ISmsSender sms,
    IOptions<OtpOptions> options,
    TimeProvider clock,
    ILogger<OtpService> logger) : IOtpService
{
    private static readonly TimeSpan SendWindow = TimeSpan.FromHours(1);
    private readonly OtpOptions _options = options.Value;

    public async Task<Result<SendOtpResponse>> SendAsync(User user, CancellationToken ct)
    {
        var now = clock.GetUtcNow();
        var cooldown = TimeSpan.FromSeconds(_options.ResendCooldownSeconds);

        var challenge = await db.OtpChallenges.FirstOrDefaultAsync(c => c.UserId == user.Id, ct);
        if (challenge is null)
        {
            challenge = new OtpChallenge { UserId = user.Id, CodeHash = "", WindowStartedAt = now };
            db.OtpChallenges.Add(challenge);
        }
        else if (challenge.SentAt + cooldown > now)
        {
            var wait = (int)Math.Ceiling((challenge.SentAt + cooldown - now).TotalSeconds);
            return new Error(ErrorKind.TooManyRequests, $"Please wait {wait} seconds before requesting a new code.");
        }
        else if (challenge.WindowStartedAt + SendWindow <= now)
        {
            challenge.WindowStartedAt = now;
            challenge.SendsInWindow = 0;
        }

        if (challenge.SendsInWindow >= _options.MaxSendsPerHour)
        {
            return new Error(ErrorKind.TooManyRequests, "Too many codes requested. Please try again in an hour.");
        }

        var code = RandomNumberGenerator.GetInt32(1_000_000).ToString("D6");
        challenge.CodeHash = Hash(user.Id, code);
        challenge.SentAt = now;
        challenge.ExpiresAt = now.AddMinutes(_options.ExpiryMinutes);
        challenge.Attempts = 0;
        challenge.SendsInWindow++;

        try
        {
            await db.SaveChangesAsync(ct);
        }
        catch (DbUpdateException e)
        {
            // Normally another request for the same number got there first and is sending its own code.
            logger.LogInformation(e, "Login code for {Phone} not saved", PhoneNumber.Mask(user.PhoneNumber));
            return new Error(ErrorKind.TooManyRequests, "A code was just requested. Please wait a moment.");
        }

        try
        {
            await sms.SendAsync(
                user.PhoneNumber,
                $"{code} is your Expense Tracker login code. It expires in {_options.ExpiryMinutes} minutes. Do not share it.",
                ct);
        }
        catch (Exception e) when (!ct.IsCancellationRequested)
        {
            logger.LogError(e, "Could not send a login code to {Phone}", PhoneNumber.Mask(user.PhoneNumber));

            // Nothing arrived, so let the user retry at once. The hourly cap still applies.
            await db.OtpChallenges
                .Where(c => c.UserId == user.Id)
                .ExecuteUpdateAsync(s => s
                    .SetProperty(c => c.ExpiresAt, now)
                    .SetProperty(c => c.SentAt, now - cooldown), ct);
            return new Error(ErrorKind.Unavailable, "We could not send the SMS. Please try again.");
        }

        return new SendOtpResponse(
            _options.ExpiryMinutes * 60,
            _options.ResendCooldownSeconds,
            _options.ExposeCodeInResponse ? code : null);
    }

    public async Task<Error?> VerifyAsync(Guid userId, string code, CancellationToken ct)
    {
        var now = clock.GetUtcNow();
        var live = db.OtpChallenges.Where(c => c.UserId == userId && c.ExpiresAt > now);

        // Count the attempt in one SQL statement before looking at the code, so
        // parallel guesses cannot slip past the limit.
        var counted = await live
            .Where(c => c.Attempts < _options.MaxAttempts)
            .ExecuteUpdateAsync(s => s.SetProperty(c => c.Attempts, c => c.Attempts + 1), ct);

        if (counted == 0)
        {
            return await live.AnyAsync(ct)
                ? new Error(ErrorKind.TooManyRequests, "Too many failed attempts. Please request a new code.")
                : new Error(ErrorKind.Invalid, "This code has expired. Please request a new one.");
        }

        var challenge = await live.AsNoTracking().FirstOrDefaultAsync(ct);
        var expected = Hash(userId, code);

        if (challenge is null ||
            !CryptographicOperations.FixedTimeEquals(Encoding.ASCII.GetBytes(challenge.CodeHash), Encoding.ASCII.GetBytes(expected)))
        {
            var left = challenge is null ? 0 : _options.MaxAttempts - challenge.Attempts;
            return left <= 0
                ? new Error(ErrorKind.TooManyRequests, "Too many failed attempts. Please request a new code.")
                : new Error(ErrorKind.Invalid, $"Wrong code. {left} attempt{(left == 1 ? "" : "s")} left.");
        }

        // Only one request can use a code up.
        var used = await live
            .Where(c => c.CodeHash == expected)
            .ExecuteUpdateAsync(s => s.SetProperty(c => c.ExpiresAt, now), ct);

        return used == 1 ? null : new Error(ErrorKind.Invalid, "This code was already used. Please request a new one.");
    }

    private string Hash(Guid userId, string code) =>
        Convert.ToHexStringLower(HMACSHA256.HashData(
            Encoding.UTF8.GetBytes(_options.HashKey),
            Encoding.UTF8.GetBytes($"{userId:N}:{code}")));
}
