namespace ExpenseTracker.Core.Domain;

/// <summary>
/// Data that belongs to one user. AppDbContext hides other users' rows from every
/// query and stamps <see cref="UserId"/> on new ones.
/// </summary>
public interface IUserOwned
{
    Guid UserId { get; set; }
}
