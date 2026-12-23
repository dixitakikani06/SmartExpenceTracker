using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace ExpenseTracker.Infrastructure.Services;

public interface IDashboardService
{
    Task<MonthlyDashboardDto> GetMonthAsync(int year, int month, CancellationToken ct);
    Task<IReadOnlyList<MonthlyTrendDto>> GetTrendAsync(int months, CancellationToken ct);
}

/// <summary>
/// Month boundaries are taken in the configured time zone (IST by default), so a
/// payment at 00:30 on the 1st lands in the new month. Card-bill payments are
/// left out of totals: the card spends themselves are already counted.
/// </summary>
public sealed class DashboardService(AppDbContext db, IOptions<ReportingOptions> options) : IDashboardService
{
    private readonly TimeZoneInfo _zone = options.Value.Zone;

    public async Task<MonthlyDashboardDto> GetMonthAsync(int year, int month, CancellationToken ct)
    {
        var start = MonthStart(year, month);
        var end = MonthStart(year, month, addMonths: 1);
        var prevStart = MonthStart(year, month, addMonths: -1);

        var txns = await db.Transactions.AsNoTracking()
            .Where(t => t.OccurredAt >= start && t.OccurredAt < end)
            .OrderByDescending(t => t.OccurredAt)
            .ToListAsync(ct);

        var prevSpent = await db.Transactions.AsNoTracking()
            .Where(t => t.OccurredAt >= prevStart && t.OccurredAt < start
                        && t.Type == TransactionType.Debit && t.Category != Categories.CreditCardPayment)
            .SumAsync(t => (decimal?)t.Amount, ct) ?? 0m;

        var counted = txns.Where(t => !Categories.IsInternalMovement(t.Category)).ToList();
        var debits = counted.Where(t => t.Type == TransactionType.Debit).ToList();
        var credits = counted.Where(t => t.Type == TransactionType.Credit).ToList();

        var spent = debits.Sum(t => t.Amount);
        var received = credits.Sum(t => t.Amount);

        var byCategory = debits
            .GroupBy(t => t.Category)
            .Select(g => new CategoryTotalDto(
                g.Key,
                g.Sum(t => t.Amount),
                g.Count(),
                spent == 0 ? 0 : Math.Round((double)(g.Sum(t => t.Amount) / spent) * 100, 1)))
            .OrderByDescending(c => c.Amount)
            .ToList();

        var daysInMonth = DateTime.DaysInMonth(year, month);
        var daily = Enumerable.Range(1, daysInMonth)
            .Select(d => new DateOnly(year, month, d))
            .Select(date => new DailyTotalDto(
                date,
                debits.Where(t => LocalDate(t.OccurredAt) == date).Sum(t => t.Amount),
                credits.Where(t => LocalDate(t.OccurredAt) == date).Sum(t => t.Amount)))
            .ToList();

        var topMerchants = debits
            .Where(t => t.Merchant is not null)
            .GroupBy(t => t.Merchant!)
            .Select(g => new MerchantTotalDto(
                g.Key,
                g.GroupBy(t => t.Category).OrderByDescending(c => c.Count()).First().Key,
                g.Sum(t => t.Amount),
                g.Count()))
            .OrderByDescending(m => m.Amount)
            .Take(5)
            .ToList();

        return new MonthlyDashboardDto(
            year,
            month,
            spent,
            received,
            received - spent,
            txns.Count,
            prevSpent,
            byCategory,
            daily,
            topMerchants,
            txns.Take(10).Select(TransactionDto.From).ToList());
    }

    public async Task<IReadOnlyList<MonthlyTrendDto>> GetTrendAsync(int months, CancellationToken ct)
    {
        var nowLocal = TimeZoneInfo.ConvertTime(DateTimeOffset.UtcNow, _zone);
        var firstMonth = new DateOnly(nowLocal.Year, nowLocal.Month, 1).AddMonths(-(months - 1));
        var start = MonthStart(firstMonth.Year, firstMonth.Month);

        var rows = await db.Transactions.AsNoTracking()
            .Where(t => t.OccurredAt >= start && t.Category != Categories.CreditCardPayment)
            .Select(t => new { t.OccurredAt, t.Amount, t.Type })
            .ToListAsync(ct);

        return Enumerable.Range(0, months)
            .Select(firstMonth.AddMonths)
            .Select(m =>
            {
                var inMonth = rows.Where(r =>
                {
                    var d = LocalDate(r.OccurredAt);
                    return d.Year == m.Year && d.Month == m.Month;
                }).ToList();

                return new MonthlyTrendDto(
                    m.Year,
                    m.Month,
                    inMonth.Where(r => r.Type == TransactionType.Debit).Sum(r => r.Amount),
                    inMonth.Where(r => r.Type == TransactionType.Credit).Sum(r => r.Amount));
            })
            .ToList();
    }

    private DateTimeOffset MonthStart(int year, int month, int addMonths = 0)
    {
        var local = new DateTime(year, month, 1, 0, 0, 0, DateTimeKind.Unspecified).AddMonths(addMonths);
        return new DateTimeOffset(local, _zone.GetUtcOffset(local));
    }

    private DateOnly LocalDate(DateTimeOffset value) =>
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(value, _zone).DateTime);
}
