using ExpenseTracker.Api.Setup;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Infrastructure.Users;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace ExpenseTracker.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/v1/users/profile")]
public sealed class UsersController(IProfileService profiles) : ControllerBase
{
    private const int MaxPhotoBytes = 5 * 1024 * 1024;

    [HttpGet]
    public async Task<ActionResult<UserProfileDto>> Get(CancellationToken ct) =>
        this.ToActionResult(await profiles.GetAsync(ct));

    [HttpPut]
    public async Task<ActionResult<UserProfileDto>> Update(UpdateProfileRequest request, CancellationToken ct) =>
        this.ToActionResult(await profiles.UpdateAsync(request, ct));

    [HttpPut("biometric")]
    public async Task<ActionResult<UserProfileDto>> UpdateBiometric(UpdateBiometricRequest request, CancellationToken ct) =>
        this.ToActionResult(await profiles.SetBiometricAsync(request.IsEnabled, ct));

    /// <summary>Replace the profile photo. JPEG, PNG or WebP, at most 5 MB, in form field "file".</summary>
    [HttpPost("photo")]
    [RequestSizeLimit(MaxPhotoBytes + 10_000)]
    public async Task<ActionResult<UserProfileDto>> UploadPhoto(IFormFile file, CancellationToken ct)
    {
        await using var stream = file.OpenReadStream();
        return this.ToActionResult(await profiles.SetPhotoAsync(stream, ct));
    }

    [HttpGet("photo")]
    public async Task<IActionResult> GetPhoto(CancellationToken ct)
    {
        var result = await profiles.GetPhotoAsync(ct);
        return result.Value is { } photo ? File(photo.Content, photo.ContentType) : this.ToProblem(result.Error!);
    }
}
