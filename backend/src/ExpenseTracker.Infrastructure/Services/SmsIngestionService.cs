using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Categorization;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Core.Parsing;
using ExpenseTracker.Core.Services;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace ExpenseTracker.Infrastructure.Services;

/// <summary>
/// Turns a batch of SMS from the phone into transactions. Safe to call again with
/// the same messages: already-seen SMS are skipped by content hash, and a second SMS
/// about the same payment (bank + UPI app) is linked instead of counted twice.
/// </summary>
public sealed class SmsIngestionService(
    AppDbContext db,
    ITransactionSmsParser parser,
    ITransactionCategorizer categorizer,
    IMerchantMemoryStore merchants,
    IDuplicateTransactionFinder duplicates,
    ILogger<SmsIngestionService> logger) : ISmsIngestionService
{
    public async Task<SmsBatchResult> IngestAsync(SmsBatchRequest request, CancellationToken ct)
    {
        var incoming = request.Messages
            .Select(m => (Message: m, Hash: SmsContentHash.Compute(m.Sender, m.Body, m.ReceivedAt)))
            .DistinctBy(x => x.Hash)
            .ToList();

        var hashes = incoming.Select(x => x.Hash).ToList();
        var seen = (await db.RawSms
                .Where(r => hashes.Contains(r.ContentHash))
                .Select(r => r.ContentHash)
                .ToListAsync(ct))
            .ToHashSet();

        var memory = await merchants.LoadAsync(ct);

        int created = 0, duplicateCount = 0, ignored = 0;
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

            var existing = await duplicates.FindAsync(parsed, message.ReceivedAt, addedThisBatch, ct);
            if (existing is not null)
            {
                raw.Status = SmsParseStatus.DuplicateTransaction;
                raw.TransactionId = existing.Id;
                duplicateCount++;
            }
            else
            {
                // The user's name for the UPI ID goes first, so their rule for that name decides the category.
                parsed = memory.ApplyNames(parsed);
                var category = categorizer.Categorize(parsed, message.Body, memory.CategoryRules);
                var transaction = NewTransaction(parsed, message.ReceivedAt, category);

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

        var alreadySynced = request.Messages.Count - created - duplicateCount - ignored;
        logger.LogInformation(
            "SMS batch from {DeviceId}: {Received} received, {Created} new, {Duplicates} duplicate txns, {Ignored} not transactional, {Already} already synced",
            request.DeviceId, request.Messages.Count, created, duplicateCount, ignored, alreadySynced);

        return new SmsBatchResult(request.Messages.Count, created, alreadySynced, duplicateCount, ignored);
    }

    private static Transaction NewTransaction(ParsedTransaction parsed, DateTimeOffset occurredAt, CategoryResult category) => new()
    {
        Amount = parsed.Amount,
        Type = parsed.Type,
        Channel = parsed.Channel,
        OccurredAt = occurredAt,
        Merchant = parsed.Merchant,
        CounterpartyVpa = parsed.CounterpartyVpa,
        Bank = parsed.Bank,
        AccountLast4 = parsed.AccountLast4,
        ReferenceNumber = parsed.ReferenceNumber,
        AvailableBalance = parsed.AvailableBalance,
        Category = category.Category,
        CategorySource = category.Source,
    };
}
