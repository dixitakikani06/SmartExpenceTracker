namespace ExpenseTracker.Core.Abstractions;

/// <summary>The signed-in user of the current request.</summary>
public interface ICurrentUser
{
    /// <summary>Null when nobody is signed in.</summary>
    Guid? Id { get; }
}
