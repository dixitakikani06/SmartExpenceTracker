using ExpenseTracker.Core.Abstractions;
using Microsoft.IdentityModel.JsonWebTokens;

namespace ExpenseTracker.Api.Auth;

/// <summary>Reads the user id from the validated access token of the current request.</summary>
public sealed class HttpCurrentUser(IHttpContextAccessor http) : ICurrentUser
{
    public Guid? Id => Guid.TryParse(http.HttpContext?.User.FindFirst(JwtRegisteredClaimNames.Sub)?.Value, out var id) ? id : null;
}
