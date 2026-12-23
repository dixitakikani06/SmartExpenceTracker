using System.ComponentModel.DataAnnotations;

namespace ExpenseTracker.Infrastructure.Auth;

public sealed class LoginSessionOptions
{
    public const string Section = "Session";

    /// <summary>A phone that has not opened the app for this long needs a new OTP.</summary>
    [Range(1, 90)]
    public int RefreshTokenDays { get; set; } = 7;
}
