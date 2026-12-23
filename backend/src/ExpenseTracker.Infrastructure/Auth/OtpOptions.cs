using System.ComponentModel.DataAnnotations;

namespace ExpenseTracker.Infrastructure.Auth;

public sealed class OtpOptions
{
    public const string Section = "Otp";

    /// <summary>Secret for hashing codes. Without it, a leaked database would reveal 6-digit codes instantly.</summary>
    [Required(ErrorMessage = "Otp:HashKey is not set."), MinLength(32, ErrorMessage = "Otp:HashKey must be at least 32 characters.")]
    public string HashKey { get; set; } = "";

    [Range(1, 30)]
    public int ExpiryMinutes { get; set; } = 5;

    [Range(10, 600)]
    public int ResendCooldownSeconds { get; set; } = 60;

    [Range(1, 10)]
    public int MaxAttempts { get; set; } = 5;

    /// <summary>Caps SMS cost, and how many codes an attacker can guess against one number.</summary>
    [Range(1, 50)]
    public int MaxSendsPerHour { get; set; } = 5;

    /// <summary>Countries that may receive an SMS, e.g. "+91". Empty allows all, which invites SMS-pumping fraud.</summary>
    public string[] AllowedDialPrefixes { get; set; } = [];

    /// <summary>Returns the code in the API response. Startup fails if this is on outside Development.</summary>
    public bool ExposeCodeInResponse { get; set; }
}
