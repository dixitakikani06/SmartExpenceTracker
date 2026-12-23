using ExpenseTracker.Api.Setup;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Infrastructure.Auth;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace ExpenseTracker.Api.Controllers;

[ApiController]
[AllowAnonymous]
[EnableRateLimiting(RateLimitSetup.Auth)]
[Route("api/v1/auth")]
public sealed class AuthController(IAuthService auth, ISessionService sessions) : ControllerBase
{
    /// <summary>Text a login code to a phone number. The first request for a number creates its account.</summary>
    [HttpPost("send-otp")]
    public async Task<ActionResult<SendOtpResponse>> SendOtp(SendOtpRequest request, CancellationToken ct) =>
        this.ToActionResult(await auth.SendOtpAsync(request.PhoneNumber, ct));

    /// <summary>Swap a correct code for tokens.</summary>
    [HttpPost("verify-otp")]
    public async Task<ActionResult<SignInResponse>> VerifyOtp(VerifyOtpRequest request, CancellationToken ct) =>
        this.ToActionResult(await auth.VerifyOtpAsync(request.PhoneNumber, request.Code, ct));

    /// <summary>Swap a refresh token for a new pair. 401 means the session is over; sign in again.</summary>
    [HttpPost("refresh-token")]
    public async Task<ActionResult<AuthTokensDto>> Refresh(RefreshTokenRequest request, CancellationToken ct) =>
        this.ToActionResult(await sessions.RefreshAsync(request.RefreshToken, ct));

    /// <summary>End this device's session. Works with an expired access token; holding the refresh token is proof enough.</summary>
    [HttpPost("logout")]
    public async Task<IActionResult> Logout(RefreshTokenRequest request, CancellationToken ct)
    {
        await sessions.EndAsync(request.RefreshToken, ct);
        return NoContent();
    }
}
