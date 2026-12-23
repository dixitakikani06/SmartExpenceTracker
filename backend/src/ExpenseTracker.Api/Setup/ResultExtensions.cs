using ExpenseTracker.Core.Common;
using Microsoft.AspNetCore.Mvc;

namespace ExpenseTracker.Api.Setup;

public static class ResultExtensions
{
    /// <summary>200 with the value, or an RFC 7807 problem whose detail can be shown to the user.</summary>
    public static ActionResult<T> ToActionResult<T>(this ControllerBase controller, Result<T> result) =>
        result.Error is { } error ? controller.ToProblem(error) : controller.Ok(result.Value);

    public static ObjectResult ToProblem(this ControllerBase controller, Error error) =>
        controller.Problem(detail: error.Message, statusCode: error.Kind switch
        {
            ErrorKind.Invalid => StatusCodes.Status400BadRequest,
            ErrorKind.Unauthorized => StatusCodes.Status401Unauthorized,
            ErrorKind.Forbidden => StatusCodes.Status403Forbidden,
            ErrorKind.NotFound => StatusCodes.Status404NotFound,
            ErrorKind.TooManyRequests => StatusCodes.Status429TooManyRequests,
            ErrorKind.Unavailable => StatusCodes.Status503ServiceUnavailable,
            _ => throw new ArgumentOutOfRangeException(nameof(error), error.Kind, null),
        });
}
