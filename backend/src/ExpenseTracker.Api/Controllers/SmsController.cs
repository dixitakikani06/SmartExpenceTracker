using ExpenseTracker.Api.Setup;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Infrastructure.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace ExpenseTracker.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/v1/sms")]
public sealed class SmsController(ISmsIngestionService ingestion) : ControllerBase
{
    /// <summary>
    /// Upload bank / UPI SMS read on the phone. Idempotent: re-sending the same
    /// messages creates nothing new. Max 500 messages per call.
    /// </summary>
    [HttpPost("batch")]
    [EnableRateLimiting(RateLimitSetup.Ingest)]
    [RequestSizeLimit(2_000_000)]
    [ProducesResponseType<SmsBatchResult>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public Task<SmsBatchResult> UploadBatch(SmsBatchRequest request, CancellationToken ct) =>
        ingestion.IngestAsync(request, ct);
}
