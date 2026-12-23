using System.ComponentModel.DataAnnotations;
using ExpenseTracker.Core.Abstractions;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;

namespace ExpenseTracker.Infrastructure.Users;

public sealed class PhotoStorageOptions
{
    public const string Section = "PhotoStorage";

    /// <summary>Folder for profile photos; relative paths start at the app folder. Must survive deployments.</summary>
    [Required]
    public string Folder { get; set; } = "App_Data/photos";
}

/// <summary>Photos on local disk, outside wwwroot so they are only served through the authenticated API.</summary>
public sealed class LocalPhotoStorage(IOptions<PhotoStorageOptions> options, IHostEnvironment env) : IPhotoStorage
{
    private readonly string _root = Path.Combine(env.ContentRootPath, options.Value.Folder);

    public async Task<string> SaveAsync(Stream content, string extension, CancellationToken ct)
    {
        Directory.CreateDirectory(_root);
        var name = $"{Guid.NewGuid():N}{extension}";
        await using var file = new FileStream(FullPath(name), FileMode.CreateNew, FileAccess.Write);
        await content.CopyToAsync(file, ct);
        return name;
    }

    public Stream? OpenRead(string fileName)
    {
        var path = FullPath(fileName);
        return File.Exists(path) ? File.OpenRead(path) : null;
    }

    public void Delete(string fileName)
    {
        var path = FullPath(fileName);
        if (File.Exists(path))
        {
            File.Delete(path);
        }
    }

    private string FullPath(string fileName) => Path.Combine(_root, Path.GetFileName(fileName));
}
