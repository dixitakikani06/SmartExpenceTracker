using ExpenseTracker.Core.Domain;

namespace ExpenseTracker.Core.Abstractions;

public sealed record AccessToken(string Value, DateTimeOffset ExpiresAt);

public interface IAccessTokenIssuer
{
    AccessToken Issue(User user);
}
