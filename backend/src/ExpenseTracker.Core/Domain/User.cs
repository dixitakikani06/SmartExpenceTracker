namespace ExpenseTracker.Core.Domain;

/// <summary>A person who signs in with their phone number. Created on their first OTP request.</summary>
public class User
{
    public Guid Id { get; set; } = Guid.NewGuid();

    /// <summary>E.164, unique. This is the login identity.</summary>
    public required string PhoneNumber { get; set; }

    /// <summary>When the first correct OTP was entered. Null means the number is still unproven.</summary>
    public DateTimeOffset? PhoneVerifiedAt { get; set; }

    public string? FullName { get; set; }
    public string? Email { get; set; }
    public string? Country { get; set; }
    public string? PhotoFile { get; set; }

    /// <summary>False blocks sign-in and token refresh.</summary>
    public bool IsActive { get; set; } = true;

    /// <summary>Lets the server switch biometric unlock off. Biometric data itself never leaves the phone.</summary>
    public bool IsBiometricEnabled { get; set; }

    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
}
