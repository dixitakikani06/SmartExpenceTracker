namespace ExpenseTracker.Infrastructure.Sms;

public sealed class SmsOptions
{
    public const string Section = "Sms";
    public const string LogProvider = "Log";

    /// <summary>Which <see cref="Core.Abstractions.ISmsSender"/> to use. "Log" works in Development only.</summary>
    public string Provider { get; set; } = "";
}
