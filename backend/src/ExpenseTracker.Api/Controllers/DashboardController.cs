using System.ComponentModel.DataAnnotations;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Infrastructure.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace ExpenseTracker.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/v1")]
public sealed class DashboardController(IDashboardService dashboard) : ControllerBase
{
    /// <summary>Totals, category split, daily spend and top merchants for one month.</summary>
    [HttpGet("dashboard/monthly")]
    public Task<MonthlyDashboardDto> Monthly(
        [FromQuery, Range(2000, 2100)] int year,
        [FromQuery, Range(1, 12)] int month,
        CancellationToken ct) =>
        dashboard.GetMonthAsync(year, month, ct);

    /// <summary>Spent and received per month, oldest first, ending with the current month.</summary>
    [HttpGet("dashboard/trend")]
    public Task<IReadOnlyList<MonthlyTrendDto>> Trend([FromQuery, Range(1, 24)] int months = 6, CancellationToken ct = default) =>
        dashboard.GetTrendAsync(months, ct);

    [HttpGet("categories")]
    public IReadOnlyList<string> Categories() => Core.Domain.Categories.All;
}
