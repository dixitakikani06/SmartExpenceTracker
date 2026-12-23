using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Common;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace ExpenseTracker.Infrastructure.Users;

public interface IProfileService
{
    Task<Result<UserProfileDto>> GetAsync(CancellationToken ct);
    Task<Result<UserProfileDto>> UpdateAsync(UpdateProfileRequest request, CancellationToken ct);
    Task<Result<UserProfileDto>> SetBiometricAsync(bool enabled, CancellationToken ct);

    /// <param name="content">A seekable stream.</param>
    Task<Result<UserProfileDto>> SetPhotoAsync(Stream content, CancellationToken ct);
    Task<Result<PhotoContent>> GetPhotoAsync(CancellationToken ct);
}

/// <summary>The signed-in user's own profile.</summary>
public sealed class ProfileService(
    AppDbContext db,
    ICurrentUser currentUser,
    IPhotoStorage photos,
    TimeProvider clock) : IProfileService
{
    private static readonly Error NotSignedIn = new(ErrorKind.Unauthorized, "Please sign in again.");

    public async Task<Result<UserProfileDto>> GetAsync(CancellationToken ct) =>
        await FindAsync(ct) is { } user ? UserProfileDto.From(user) : NotSignedIn;

    public Task<Result<UserProfileDto>> UpdateAsync(UpdateProfileRequest request, CancellationToken ct) =>
        ChangeAsync(u =>
        {
            u.FullName = request.FullName.Trim();
            u.Email = NullIfBlank(request.Email);
            u.Country = NullIfBlank(request.Country);
        }, ct);

    public Task<Result<UserProfileDto>> SetBiometricAsync(bool enabled, CancellationToken ct) =>
        ChangeAsync(u => u.IsBiometricEnabled = enabled, ct);

    public async Task<Result<UserProfileDto>> SetPhotoAsync(Stream content, CancellationToken ct)
    {
        var header = new byte[12];
        var read = await content.ReadAtLeastAsync(header, header.Length, throwOnEndOfStream: false, ct);
        if (ImageType.DetectExtension(header.AsSpan(0, read)) is not { } extension)
        {
            return new Error(ErrorKind.Invalid, "The photo must be a JPEG, PNG or WebP image.");
        }

        content.Position = 0;
        var fileName = await photos.SaveAsync(content, extension, ct);

        string? previous = null;
        var result = await ChangeAsync(u =>
        {
            previous = u.PhotoFile;
            u.PhotoFile = fileName;
        }, ct);

        // Clean up whichever file nobody points to any more.
        var orphan = result.Error is null ? previous : fileName;
        if (orphan is not null)
        {
            photos.Delete(orphan);
        }

        return result;
    }

    public async Task<Result<PhotoContent>> GetPhotoAsync(CancellationToken ct)
    {
        if (await FindAsync(ct) is not { } user)
        {
            return NotSignedIn;
        }

        return user.PhotoFile is { } name && photos.OpenRead(name) is { } stream
            ? new PhotoContent(stream, ImageType.ContentType(name))
            : new Error(ErrorKind.NotFound, "No profile photo.");
    }

    private async Task<Result<UserProfileDto>> ChangeAsync(Action<User> change, CancellationToken ct)
    {
        if (await FindAsync(ct) is not { } user)
        {
            return NotSignedIn;
        }

        change(user);
        user.UpdatedAt = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
        return UserProfileDto.From(user);
    }

    private Task<User?> FindAsync(CancellationToken ct) =>
        db.Users.FirstOrDefaultAsync(u => u.Id == currentUser.Id && u.IsActive, ct);

    private static string? NullIfBlank(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();
}
