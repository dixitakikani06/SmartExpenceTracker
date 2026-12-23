using System.ComponentModel.DataAnnotations;

namespace ExpenseTracker.Core.Contracts;

public sealed record SmsMessageDto
{
    [Required, StringLength(64, MinimumLength = 1)]
    public required string Sender { get; init; }

    [Required, StringLength(2000, MinimumLength = 1)]
    public required string Body { get; init; }

    /// <summary>When the phone received the SMS.</summary>
    public required DateTimeOffset ReceivedAt { get; init; }
}

public sealed record SmsBatchRequest
{
    [Required, StringLength(100, MinimumLength = 1)]
    public required string DeviceId { get; init; }

    [Required, MinLength(1), MaxLength(500)]
    public required List<SmsMessageDto> Messages { get; init; }
}

public sealed record SmsBatchResult(
    int Received,
    int Created,
    int AlreadySynced,
    int DuplicateTransactions,
    int NotTransactional);
