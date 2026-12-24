using ExpenseTracker.Core.Contracts;

namespace ExpenseTracker.Core.Services;

public interface IDashboardService
{
    Task<MonthlyDashboardDto> GetMonthAsync(int year, int month, CancellationToken ct);
    Task<IReadOnlyList<MonthlyTrendDto>> GetTrendAsync(int months, CancellationToken ct);
}
