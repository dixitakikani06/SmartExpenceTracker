using System.ComponentModel.DataAnnotations;
using ExpenseTracker.Core.Domain;

namespace ExpenseTracker.Core.Contracts;

/// <param name="PhotoVersion">Changes whenever the photo does; null when there is none.</param>
public sealed record UserProfileDto(
    Guid Id,
    string PhoneNumber,
    string? FullName,
    string? Email,
    string? Country,
    string? PhotoVersion,
    bool IsBiometricEnabled)
{
    public static UserProfileDto From(User u) => new(
        u.Id, u.PhoneNumber, u.FullName, u.Email, u.Country,
        u.PhotoFile is null ? null : Path.GetFileNameWithoutExtension(u.PhotoFile),
        u.IsBiometricEnabled);
}

/// <summary>The phone number is the login identity, so it cannot be changed here.</summary>
public sealed record UpdateProfileRequest
{
    [Required, StringLength(100, MinimumLength = 1)]
    public required string FullName { get; init; }

    [EmailAddress, StringLength(254)]
    public string? Email { get; init; }

    [StringLength(60)]
    public string? Country { get; init; }
}

public sealed record UpdateBiometricRequest
{
    public required bool IsEnabled { get; init; }
}

public sealed record PhotoContent(Stream Content, string ContentType);
