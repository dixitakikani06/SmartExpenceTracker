namespace ExpenseTracker.Core.Domain;

public enum TransactionType
{
    Debit = 1,
    Credit = 2,
}

public enum PaymentChannel
{
    Unknown = 0,
    Upi = 1,
    Card = 2,
    NetBanking = 3,
    Atm = 4,
    Wallet = 5,
}

/// <summary>Where a transaction's category came from. Higher-trust sources win.</summary>
public enum CategorySource
{
    Default = 0,
    Rule = 1,
    Ai = 2,
    UserRule = 3,
    User = 4,
}

public enum SmsParseStatus
{
    // Messages that are not a completed money movement (OTPs, offers, reminders)
    // are counted and dropped, never stored.

    /// <summary>A new transaction was created from this SMS.</summary>
    Parsed = 1,

    /// <summary>The SMS describes a transaction that another SMS already recorded (same reference).</summary>
    DuplicateTransaction = 3,
}
