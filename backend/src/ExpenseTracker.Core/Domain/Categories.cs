namespace ExpenseTracker.Core.Domain;

/// <summary>The fixed category list. Stored as strings so new ones need no migration.</summary>
public static class Categories
{
    public const string Groceries = "Groceries";
    public const string FoodAndDining = "Food & Dining";
    public const string Shopping = "Shopping";
    public const string Transport = "Transport";
    public const string Fuel = "Fuel";
    public const string BillsAndUtilities = "Bills & Utilities";
    public const string MobileAndInternet = "Mobile & Internet";
    public const string Entertainment = "Entertainment";
    public const string Health = "Health";
    public const string Education = "Education";
    public const string Rent = "Rent";
    public const string Travel = "Travel";
    public const string EmiAndLoans = "EMI & Loans";
    public const string Investments = "Investments";
    public const string Insurance = "Insurance";
    public const string CashWithdrawal = "Cash Withdrawal";
    public const string Transfers = "Transfers";
    public const string Income = "Income";
    public const string Refund = "Refund";
    public const string CreditCardPayment = "Credit Card Payment";
    public const string Other = "Other";

    public static readonly IReadOnlyList<string> All =
    [
        Groceries, FoodAndDining, Shopping, Transport, Fuel, BillsAndUtilities,
        MobileAndInternet, Entertainment, Health, Education, Rent, Travel,
        EmiAndLoans, Investments, Insurance, CashWithdrawal, Transfers,
        Income, Refund, CreditCardPayment, Other,
    ];

    /// <summary>
    /// Money that only moves between your own accounts (paying your card bill).
    /// Left out of spent/received totals so card spends are not counted twice.
    /// </summary>
    public static bool IsInternalMovement(string category) =>
        category == CreditCardPayment;

    public static bool IsValid(string category) =>
        All.Contains(category, StringComparer.Ordinal);
}
