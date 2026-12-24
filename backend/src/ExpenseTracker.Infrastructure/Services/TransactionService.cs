using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Categorization;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Core.Services;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace ExpenseTracker.Infrastructure.Services;

public sealed class TransactionService(
    AppDbContext db,
    IMerchantMemoryStore merchants,
    IOptions<ReportingOptions> options) : ITransactionService
{
    private readonly TimeZoneInfo _zone = options.Value.Zone;

    public async Task<PagedResult<TransactionDto>> ListAsync(TransactionQuery query, CancellationToken ct)
    {
        var q = db.Transactions.AsNoTracking();

        if (query.From is { } from)
        {
            var start = LocalDayStart(from);
            q = q.Where(t => t.OccurredAt >= start);
        }

        if (query.To is { } to)
        {
            var end = LocalDayStart(to.AddDays(1));
            q = q.Where(t => t.OccurredAt < end);
        }

        if (query.Type is { } type)
        {
            q = q.Where(t => t.Type == type);
        }

        if (!string.IsNullOrWhiteSpace(query.Category))
        {
            q = q.Where(t => t.Category == query.Category);
        }

        if (!string.IsNullOrWhiteSpace(query.Search))
        {
            var term = query.Search.Trim();
            q = q.Where(t =>
                (t.Merchant != null && t.Merchant.Contains(term)) ||
                (t.CounterpartyVpa != null && t.CounterpartyVpa.Contains(term)) ||
                (t.Note != null && t.Note.Contains(term)));
        }

        var total = await q.CountAsync(ct);
        var items = await q
            .OrderByDescending(t => t.OccurredAt)
            .Skip((query.Page - 1) * query.PageSize)
            .Take(query.PageSize)
            .ToListAsync(ct);

        return new PagedResult<TransactionDto>(items.Select(TransactionDto.From).ToList(), query.Page, query.PageSize, total);
    }

    public async Task<TransactionDto?> GetAsync(Guid id, CancellationToken ct)
    {
        var t = await db.Transactions.AsNoTracking().FirstOrDefaultAsync(x => x.Id == id, ct);
        return t is null ? null : TransactionDto.From(t);
    }

    public async Task<UpdateTransactionResult?> UpdateAsync(Guid id, UpdateTransactionRequest request, CancellationToken ct)
    {
        var t = await db.Transactions.FirstOrDefaultAsync(x => x.Id == id, ct);
        if (t is null)
        {
            return null;
        }

        var now = DateTimeOffset.UtcNow;
        var othersUpdated = new HashSet<Guid>();

        if (request.Note is not null)
        {
            t.Note = request.Note.Length == 0 ? null : request.Note;
        }

        // Renamed first, so a category chosen in the same request is remembered under the new name.
        if (!string.IsNullOrWhiteSpace(request.Merchant))
        {
            var oldName = t.Merchant;
            var name = request.Merchant.Trim();
            t.Merchant = name;

            if (request.ApplyToMerchant && t.CounterpartyVpa is not null)
            {
                await merchants.RememberNameAsync(t.CounterpartyVpa, name, ct);

                // Only rows still showing the old or no name; ones the user named differently keep their name.
                var unnamed = await SameMerchant(db.Transactions, t)
                    .Where(x => x.Id != t.Id && (x.Merchant == null || x.Merchant == oldName) && x.Merchant != name)
                    .ToListAsync(ct);
                foreach (var other in unnamed)
                {
                    other.Merchant = name;
                    other.UpdatedAt = now;
                    othersUpdated.Add(other.Id);
                }
            }
        }

        if (request.Category is not null)
        {
            t.Category = request.Category;
            t.CategorySource = CategorySource.User;

            var key = MerchantKey.From(t.Merchant, t.CounterpartyVpa);
            if (request.ApplyToMerchant && key is not null)
            {
                await merchants.RememberCategoryAsync(key, request.Category, ct);

                // Re-label this merchant's other transactions, except ones the user set by hand.
                var others = await SameMerchant(db.Transactions, t)
                    .Where(x => x.Id != t.Id && x.CategorySource != CategorySource.User)
                    .ToListAsync(ct);
                foreach (var other in others)
                {
                    other.Category = request.Category;
                    other.CategorySource = CategorySource.UserRule;
                    other.UpdatedAt = now;
                    othersUpdated.Add(other.Id);
                }
            }
        }

        t.UpdatedAt = now;
        await db.SaveChangesAsync(ct);
        return new UpdateTransactionResult(TransactionDto.From(t), othersUpdated.Count);
    }

    private static IQueryable<Transaction> SameMerchant(IQueryable<Transaction> q, Transaction t) =>
        t.CounterpartyVpa is not null
            ? q.Where(x => x.CounterpartyVpa == t.CounterpartyVpa)
            : q.Where(x => x.CounterpartyVpa == null && x.Merchant == t.Merchant);

    private DateTimeOffset LocalDayStart(DateOnly date)
    {
        var local = date.ToDateTime(TimeOnly.MinValue);
        return new DateTimeOffset(local, _zone.GetUtcOffset(local));
    }
}
