namespace ExpenseTracker.Core.Common;

/// <summary>Why an operation was refused. The API maps each kind to an HTTP status.</summary>
public enum ErrorKind
{
    Invalid,
    Unauthorized,
    Forbidden,
    NotFound,
    TooManyRequests,
    Unavailable,
}

/// <param name="Message">Safe to show to the user.</param>
public sealed record Error(ErrorKind Kind, string Message);

/// <summary>A value, or the reason there is none. For expected failures; bugs still throw.</summary>
public sealed class Result<T>
{
    private Result(T? value, Error? error) => (Value, Error) = (value, error);

    public T? Value { get; }
    public Error? Error { get; }

    public static implicit operator Result<T>(T value) => new(value, null);
    public static implicit operator Result<T>(Error error) => new(default, error);
}
