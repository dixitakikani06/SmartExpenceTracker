namespace ExpenseTracker.Core.Contracts;

public sealed record CategoryTotalDto(string Category, decimal Amount, int Count, double Percent);

public sealed record DailyTotalDto(DateOnly Date, decimal Spent, decimal Received);

public sealed record MerchantTotalDto(string Merchant, string Category, decimal Amount, int Count);

public sealed record MonthlyDashboardDto(
    int Year,
    int Month,
    decimal TotalSpent,
    decimal TotalReceived,
    decimal Net,
    int TransactionCount,
    decimal PreviousMonthSpent,
    IReadOnlyList<CategoryTotalDto> SpendByCategory,
    IReadOnlyList<DailyTotalDto> Daily,
    IReadOnlyList<MerchantTotalDto> TopMerchants,
    IReadOnlyList<TransactionDto> Recent);

public sealed record MonthlyTrendDto(int Year, int Month, decimal Spent, decimal Received);
