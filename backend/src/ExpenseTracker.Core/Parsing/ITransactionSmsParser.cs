namespace ExpenseTracker.Core.Parsing;

public interface ITransactionSmsParser
{
    /// <summary>
    /// Reads a completed debit or credit out of an SMS.
    /// Returns null for anything that is not a finished money movement
    /// (OTPs, offers, payment reminders, collect requests, failed payments).
    /// </summary>
    ParsedTransaction? Parse(string sender, string body);
}
