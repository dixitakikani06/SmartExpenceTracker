using ExpenseTracker.Core.Common;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace ExpenseTracker.Infrastructure.Auth;

public interface IAuthService
{
    Task<Result<SendOtpResponse>> SendOtpAsync(string phoneNumber, CancellationToken ct);
    Task<Result<SignInResponse>> VerifyOtpAsync(string phoneNumber, string code, CancellationToken ct);
}

/// <summary>Sign-in by phone number. The first OTP request for a number creates its account.</summary>
public sealed class AuthService(
    AppDbContext db,
    IOtpService otp,
    ISessionService sessions,
    IOptions<OtpOptions> options,
    TimeProvider clock) : IAuthService
{
    private static readonly Error BadNumber = new(ErrorKind.Invalid, "Enter a valid mobile number with country code, e.g. +919876543210.");
    private static readonly Error Deactivated = new(ErrorKind.Forbidden, "This account is deactivated. Please contact support.");

    public async Task<Result<SendOtpResponse>> SendOtpAsync(string phoneNumber, CancellationToken ct)
    {
        if (PhoneNumber.Normalize(phoneNumber) is not { } phone)
        {
            return BadNumber;
        }

        var allowed = options.Value.AllowedDialPrefixes;
        if (allowed.Length > 0 && !allowed.Any(p => phone.StartsWith(p, StringComparison.Ordinal)))
        {
            return new Error(ErrorKind.Invalid, "Sign-in is not available for this country yet.");
        }

        var user = await FindAsync(phone, ct) ?? await CreateAsync(phone, ct);
        return user.IsActive ? await otp.SendAsync(user, ct) : Deactivated;
    }

    public async Task<Result<SignInResponse>> VerifyOtpAsync(string phoneNumber, string code, CancellationToken ct)
    {
        if (PhoneNumber.Normalize(phoneNumber) is not { } phone)
        {
            return BadNumber;
        }

        var user = await FindAsync(phone, ct);
        if (user is null)
        {
            // Same answer as an expired code, so this does not reveal who has an account.
            return new Error(ErrorKind.Invalid, "This code has expired. Please request a new one.");
        }

        if (!user.IsActive)
        {
            return Deactivated;
        }

        if (await otp.VerifyAsync(user.Id, code, ct) is { } error)
        {
            return error;
        }

        var isNew = user.PhoneVerifiedAt is null;
        if (isNew)
        {
            user.PhoneVerifiedAt = user.UpdatedAt = clock.GetUtcNow();
            await db.SaveChangesAsync(ct);
        }

        var tokens = await sessions.StartAsync(user, ct);
        return new SignInResponse(tokens, UserProfileDto.From(user), isNew);
    }

    private Task<User?> FindAsync(string phone, CancellationToken ct) =>
        db.Users.FirstOrDefaultAsync(u => u.PhoneNumber == phone, ct);

    private async Task<User> CreateAsync(string phone, CancellationToken ct)
    {
        var now = clock.GetUtcNow();
        var user = new User { PhoneNumber = phone, CreatedAt = now, UpdatedAt = now };
        db.Users.Add(user);
        try
        {
            await db.SaveChangesAsync(ct);
            return user;
        }
        catch (DbUpdateException)
        {
            // A simultaneous request may have created the same number.
            db.Entry(user).State = EntityState.Detached;
            if (await FindAsync(phone, ct) is { } existing)
            {
                return existing;
            }

            throw;
        }
    }
}
