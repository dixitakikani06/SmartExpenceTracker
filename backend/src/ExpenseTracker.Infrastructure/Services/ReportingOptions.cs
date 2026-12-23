namespace ExpenseTracker.Infrastructure.Services;

public sealed class ReportingOptions
{
    public const string Section = "Reporting";

    /// <summary>IANA zone used to decide which day / month a transaction belongs to.</summary>
    public string TimeZone { get; set; } = "Asia/Kolkata";

    public TimeZoneInfo Zone => TimeZoneInfo.FindSystemTimeZoneById(TimeZone);
}
