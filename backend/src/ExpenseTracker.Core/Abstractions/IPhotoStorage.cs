namespace ExpenseTracker.Core.Abstractions;

/// <summary>Where profile photos are kept (local disk today; blob storage can replace it).</summary>
public interface IPhotoStorage
{
    /// <returns>The generated file name to store with the user.</returns>
    Task<string> SaveAsync(Stream content, string extension, CancellationToken ct);

    /// <returns>Null when the file no longer exists.</returns>
    Stream? OpenRead(string fileName);

    void Delete(string fileName);
}
