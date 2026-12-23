using ExpenseTracker.Core.Common;
using ExpenseTracker.Core.Contracts;

namespace ExpenseTracker.Core.Services;

/// <summary>Sign-in by phone number. The first OTP request for a number creates its account.</summary>
public interface IAuthService
{
    Task<Result<SendOtpResponse>> SendOtpAsync(string phoneNumber, CancellationToken ct);
    Task<Result<SignInResponse>> VerifyOtpAsync(string phoneNumber, string code, CancellationToken ct);
}
