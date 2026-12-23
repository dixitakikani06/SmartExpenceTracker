namespace ExpenseTracker.Core.Abstractions;

/// <summary>Sends a text message. Implement this once per SMS provider.</summary>
public interface ISmsSender
{
    /// <param name="phoneNumber">E.164, e.g. +919876543210.</param>
    /// <exception cref="Exception">The provider did not accept the message.</exception>
    Task SendAsync(string phoneNumber, string message, CancellationToken ct);
}
