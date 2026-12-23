using ExpenseTracker.Core.Common;
using ExpenseTracker.Core.Contracts;

namespace ExpenseTracker.Core.Services;

/// <summary>The signed-in user's own profile.</summary>
public interface IProfileService
{
    Task<Result<UserProfileDto>> GetAsync(CancellationToken ct);
    Task<Result<UserProfileDto>> UpdateAsync(UpdateProfileRequest request, CancellationToken ct);
    Task<Result<UserProfileDto>> SetBiometricAsync(bool enabled, CancellationToken ct);

    /// <param name="content">A seekable stream.</param>
    Task<Result<UserProfileDto>> SetPhotoAsync(Stream content, CancellationToken ct);
    Task<Result<PhotoContent>> GetPhotoAsync(CancellationToken ct);
}
