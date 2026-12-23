using System.ComponentModel.DataAnnotations;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.JsonWebTokens;

namespace ExpenseTracker.Api.Setup;

public sealed class RateLimitOptions
{
    public const string Section = "RateLimits";

    /// <summary>Sign-in calls per IP address. Mobile networks share addresses, so do not set this very low.</summary>
    [Range(1, 10_000)]
    public int AuthPerMinute { get; set; } = 30;

    /// <summary>SMS uploads per user.</summary>
    [Range(1, 10_000)]
    public int IngestPerMinute { get; set; } = 30;
}

public static class RateLimitSetup
{
    public const string Auth = "auth";
    public const string Ingest = "ingest";

    public static IServiceCollection AddApiRateLimits(this IServiceCollection services)
    {
        services.AddOptions<RateLimitOptions>().BindConfiguration(RateLimitOptions.Section).ValidateDataAnnotations().ValidateOnStart();
        services.AddRateLimiter(o =>
        {
            o.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
            o.AddPolicy(Auth, c => PerMinute(c.Connection.RemoteIpAddress?.ToString(), Limits(c).AuthPerMinute));
            o.AddPolicy(Ingest, c => PerMinute(c.User.FindFirst(JwtRegisteredClaimNames.Sub)?.Value, Limits(c).IngestPerMinute));
        });
        return services;
    }

    private static RateLimitOptions Limits(HttpContext c) =>
        c.RequestServices.GetRequiredService<IOptions<RateLimitOptions>>().Value;

    private static RateLimitPartition<string> PerMinute(string? key, int permits) =>
        RateLimitPartition.GetFixedWindowLimiter(key ?? "unknown", _ => new FixedWindowRateLimiterOptions
        {
            PermitLimit = permits,
            Window = TimeSpan.FromMinutes(1),
        });
}
