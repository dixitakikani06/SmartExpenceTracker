using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Categorization;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace ExpenseTracker.Infrastructure.Services;

/// <summary>Merchant names and category rules, stored per user (the context filters by user).</summary>
public sealed class MerchantMemoryStore(AppDbContext db) : IMerchantMemoryStore
{
    public async Task<MerchantMemory> LoadAsync(CancellationToken ct)
    {
        var names = await db.MerchantAliases.AsNoTracking().ToDictionaryAsync(a => a.VpaKey, a => a.Name, ct);
        var rules = await db.MerchantCategoryRules.AsNoTracking().ToDictionaryAsync(r => r.MatchKey, r => r.Category, ct);
        return new MerchantMemory(names, rules);
    }

    public async Task RememberNameAsync(string vpa, string name, CancellationToken ct)
    {
        var key = MerchantKey.ForVpa(vpa) ?? throw new ArgumentException("A UPI ID is required.", nameof(vpa));
        var alias = await db.MerchantAliases.FirstOrDefaultAsync(a => a.VpaKey == key, ct);
        if (alias is null)
        {
            db.MerchantAliases.Add(new MerchantAlias { VpaKey = key, Name = name });
        }
        else if (alias.Name != name)
        {
            alias.Name = name;
            alias.UpdatedAt = DateTimeOffset.UtcNow;
        }
    }

    public async Task RememberCategoryAsync(string matchKey, string category, CancellationToken ct)
    {
        var rule = await db.MerchantCategoryRules.FirstOrDefaultAsync(r => r.MatchKey == matchKey, ct);
        if (rule is null)
        {
            db.MerchantCategoryRules.Add(new MerchantCategoryRule { MatchKey = matchKey, Category = category });
        }
        else
        {
            rule.Category = category;
            rule.UpdatedAt = DateTimeOffset.UtcNow;
        }
    }
}
