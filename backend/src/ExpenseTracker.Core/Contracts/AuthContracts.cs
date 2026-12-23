using System.ComponentModel.DataAnnotations;

namespace ExpenseTracker.Core.Contracts;

public sealed record SendOtpRequest
{
    /// <summary>International format, e.g. +919876543210.</summary>
    [Required, StringLength(25)]
    public required string PhoneNumber { get; init; }
}

/// <param name="DevelopmentCode">The code itself, only when Otp:ExposeCodeInResponse is on (Development only).</param>
public sealed record SendOtpResponse(int ExpiresInSeconds, int ResendAfterSeconds, string? DevelopmentCode);

public sealed record VerifyOtpRequest
{
    [Required, StringLength(25)]
    public required string PhoneNumber { get; init; }

    [Required, RegularExpression("^[0-9]{6}$", ErrorMessage = "Enter the 6-digit code.")]
    public required string Code { get; init; }
}

public sealed record RefreshTokenRequest
{
    [Required, StringLength(200)]
    public required string RefreshToken { get; init; }
}

public sealed record AuthTokensDto(
    string AccessToken,
    DateTimeOffset AccessTokenExpiresAt,
    string RefreshToken,
    DateTimeOffset RefreshTokenExpiresAt);

public sealed record SignInResponse(AuthTokensDto Tokens, UserProfileDto User, bool IsNewUser);
