using System.Security.Cryptography;
using System.Text;
using ExpenseTracker.Core.Categorization;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Core.Parsing;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace ExpenseTracker.Infrastructure.Services;

public interface ISmsIngestionService
{
    Task<SmsBatchResult> IngestAsync(SmsBatchRequest request, CancellationToken ct);
}

/// <summary>
/// Turns a batch of SMS from the phone into transactions. Safe to call again with
/// the same messages: already-seen SMS are skipped by content hash, and a second SMS
/// about the same payment (bank + UPI app) is linked instead of counted twice.
/// </summary>
public sealed class SmsIngestionService(
    AppDbContext db,
    ITransactionSmsParser parser,
    ITransactionCategorizer categorizer,
    ILogger<SmsIngestionService> logger) : ISmsIngestionService
{
    public async Task<SmsBatchResult> IngestAsync(SmsBatchRequest request, CancellationToken ct)
    {
        var incoming = request.Messages
            .Select(m => (Message: m, Hash: Hash(m)))
            .DistinctBy(x => x.Hash)
            .ToList();

        var hashes = incoming.Select(x => x.Hash).ToList();
        var seen = (await db.RawSms
                .Where(r => hashes.Contains(r.ContentHash))
                .Select(r => r.ContentHash)
                .ToListAsync(ct))
            .ToHashSet();

        var userRules = await db.MerchantCategoryRules
            .AsNoTracking()
            .ToDictionaryAsync(r => r.MatchKey, r => r.Category, ct);

        int created = 0, duplicates = 0, ignored = 0;
        var addedThisBatch = new List<Transaction>();

        foreach (var (message, hash) in incoming.OrderBy(x => x.Message.ReceivedAt))
        {
            if (seen.Contains(hash))
            {
                continue;
            }

            var parsed = parser.Parse(message.Sender, message.Body);
            if (parsed is null)
            {
                ignored++;
                continue;
            }

            var raw = new RawSms
            {
                DeviceId = request.DeviceId,
                Sender = message.Sender.Trim(),
                Body = message.Body,
                ReceivedAt = message.ReceivedAt,
                ContentHash = hash,
            };

            var existing = await FindSameTransactionAsync(parsed, message.ReceivedAt, addedThisBatch, ct);
            if (existing is not null)
            {
                raw.Status = SmsParseStatus.DuplicateTransaction;
                raw.TransactionId = existing.Id;
                duplicates++;
            }
            else
            {
                var category = categorizer.Categorize(parsed, message.Body, userRules);
                var transaction = new Transaction
                {
                    Amount = parsed.Amount,
                    Type = parsed.Type,
                    Channel = parsed.Channel,
                    OccurredAt = message.ReceivedAt,
                    Merchant = parsed.Merchant,
                    CounterpartyVpa = parsed.CounterpartyVpa,
                    Bank = parsed.Bank,
                    AccountLast4 = parsed.AccountLast4,
                    ReferenceNumber = parsed.ReferenceNumber,
                    AvailableBalance = parsed.AvailableBalance,
                    Category = category.Category,
                    CategorySource = category.Source,
                };

                db.Transactions.Add(transaction);
                addedThisBatch.Add(transaction);
                raw.Status = SmsParseStatus.Parsed;
                raw.TransactionId = transaction.Id;
                created++;
            }

            db.RawSms.Add(raw);
            seen.Add(hash);
        }

        await db.SaveChangesAsync(ct);

        var alreadySynced = request.Messages.Count - created - duplicates - ignored;
        logger.LogInformation(
            "SMS batch from {DeviceId}: {Received} received, {Created} new, {Duplicates} duplicate txns, {Ignored} not transactional, {Already} already synced",
            request.DeviceId, request.Messages.Count, created, duplicates, ignored, alreadySynced);

        return new SmsBatchResult(request.Messages.Count, created, alreadySynced, duplicates, ignored);
    }

    /// <summary>
    /// Same UPI/bank reference, amount and direction within 3 days → same payment.
    /// </summary>
    private async Task<Transaction?> FindSameTransactionAsync(
        ParsedTransaction parsed, DateTimeOffset receivedAt, List<Transaction> addedThisBatch, CancellationToken ct)
    {
        if (parsed.ReferenceNumber is null)
        {
            return null;
        }

        bool Matches(Transaction t) =>
            t.ReferenceNumber == parsed.ReferenceNumber && t.Amount == parsed.Amount && t.Type == parsed.Type;

        var inBatch = addedThisBatch.FirstOrDefault(Matches);
        if (inBatch is not null)
        {
            return inBatch;
        }

        var from = receivedAt.AddDays(-3);
        var to = receivedAt.AddDays(3);
        return await db.Transactions.FirstOrDefaultAsync(t =>
            t.ReferenceNumber == parsed.ReferenceNumber &&
            t.Amount == parsed.Amount &&
            t.Type == parsed.Type &&
            t.OccurredAt >= from && t.OccurredAt <= to, ct);
    }

    private static string Hash(SmsMessageDto m)
    {
        // Minute precision: some phones report the same SMS with different milliseconds.
        var minute = m.ReceivedAt.ToUniversalTime().ToString("yyyyMMddHHmm");
        var bytes = SHA256.HashData(Encoding.UTF8.GetBytes($"{m.Sender.Trim()}\n{m.Body}\n{minute}"));
        return Convert.ToHexStringLower(bytes);
    }
}
