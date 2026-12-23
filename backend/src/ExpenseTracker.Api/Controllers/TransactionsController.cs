using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Infrastructure.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace ExpenseTracker.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/v1/transactions")]
public sealed class TransactionsController(ITransactionService transactions) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<TransactionDto>> List([FromQuery] TransactionQuery query, CancellationToken ct) =>
        transactions.ListAsync(query, ct);

    [HttpGet("{id:guid}")]
    public async Task<ActionResult<TransactionDto>> Get(Guid id, CancellationToken ct) =>
        await transactions.GetAsync(id, ct) is { } dto ? dto : NotFound();

    /// <summary>Change a transaction's category or note. By default the category is remembered for the merchant.</summary>
    [HttpPatch("{id:guid}")]
    public async Task<ActionResult<UpdateTransactionResult>> Update(Guid id, UpdateTransactionRequest request, CancellationToken ct)
    {
        if (request.Category is not null && !Categories.IsValid(request.Category))
        {
            ModelState.AddModelError(nameof(request.Category), $"Unknown category. Use one of: {string.Join(", ", Categories.All)}");
            return ValidationProblem(ModelState);
        }

        return await transactions.UpdateAsync(id, request, ct) is { } result ? result : NotFound();
    }
}
