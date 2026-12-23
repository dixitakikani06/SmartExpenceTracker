using ExpenseTracker.Core.Abstractions;
using Microsoft.Extensions.Logging;

namespace ExpenseTracker.Infrastructure.Sms;

/// <summary>Writes the message to the log instead of sending it. Startup refuses this outside Development.</summary>
public sealed class LogOnlySmsSender(ILogger<LogOnlySmsSender> logger) : ISmsSender
{
    public Task SendAsync(string phoneNumber, string message, CancellationToken ct)
    {
        logger.LogInformation("SMS to {Phone}: {Message}", phoneNumber, message);
        return Task.CompletedTask;
    }
}
