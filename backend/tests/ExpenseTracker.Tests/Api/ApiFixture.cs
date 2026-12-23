using System.Collections.Concurrent;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.RegularExpressions;
using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Infrastructure.Persistence;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;

namespace ExpenseTracker.Tests.Api;

/// <summary>The real API on a throwaway LocalDB database, with a fake SMS provider and a clock tests can move.</summary>
public sealed class ApiFixture : WebApplicationFactory<Program>, IAsyncLifetime
{
    private static int _nextPhone;
    private readonly string _database = $"ExpenseTracker_Test_{Guid.NewGuid():N}";
    private readonly string _photos = Path.Combine(Path.GetTempPath(), $"expense-photos-{Guid.NewGuid():N}");

    public FakeSms Sms { get; } = new();
    public FakeClock Clock { get; } = new();

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Development");
        builder.UseSetting("ConnectionStrings:Default",
            $"Server=(localdb)\\MSSQLLocalDB;Database={_database};Trusted_Connection=True;TrustServerCertificate=True");
        builder.UseSetting("PhotoStorage:Folder", _photos);
        builder.UseSetting("RateLimits:AuthPerMinute", "10000");
        builder.ConfigureTestServices(s =>
        {
            s.AddSingleton<ISmsSender>(Sms);
            s.AddSingleton<TimeProvider>(Clock);
        });
    }

    public Task InitializeAsync()
    {
        CreateClient().Dispose(); // starts the host, which creates the database
        return Task.CompletedTask;
    }

    async Task IAsyncLifetime.DisposeAsync()
    {
        await InDbAsync(db => db.Database.EnsureDeletedAsync());
        if (Directory.Exists(_photos))
        {
            Directory.Delete(_photos, recursive: true);
        }

        await DisposeAsync();
    }

    public static string NewPhone() => $"+9198{Interlocked.Increment(ref _nextPhone):D8}";

    public async Task<T> InDbAsync<T>(Func<AppDbContext, Task<T>> work)
    {
        using var scope = Services.CreateScope();
        return await work(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }

    public async Task<string> RequestCodeAsync(HttpClient client, string phone)
    {
        (await client.PostAsJsonAsync("/api/v1/auth/send-otp", new { phoneNumber = phone })).EnsureSuccessStatusCode();
        return Sms.LastCode(phone);
    }

    public async Task<(HttpClient Client, SignInResponse Session)> SignInAsync(string? phone = null)
    {
        phone ??= NewPhone();
        var client = CreateClient();
        var code = await RequestCodeAsync(client, phone);
        var response = await client.PostAsJsonAsync("/api/v1/auth/verify-otp", new { phoneNumber = phone, code });
        response.EnsureSuccessStatusCode();
        var session = (await response.Content.ReadFromJsonAsync<SignInResponse>())!;
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", session.Tokens.AccessToken);
        return (client, session);
    }
}

[CollectionDefinition(Name)]
public sealed class ApiCollection : ICollectionFixture<ApiFixture>
{
    public const string Name = "api";
}

public sealed partial class FakeSms : ISmsSender
{
    private readonly ConcurrentDictionary<string, string> _last = new();
    private int _count;

    public bool Fail { get; set; }
    public int Count => _count;

    public Task SendAsync(string phoneNumber, string message, CancellationToken ct)
    {
        if (Fail)
        {
            throw new HttpRequestException("provider down");
        }

        Interlocked.Increment(ref _count);
        _last[phoneNumber] = Code().Match(message).Value;
        return Task.CompletedTask;
    }

    public string LastCode(string phone) => _last[PhoneNumber.Normalize(phone)!];

    [GeneratedRegex("[0-9]{6}")]
    private static partial Regex Code();
}

public sealed class FakeClock : TimeProvider
{
    public TimeSpan Offset { get; set; }
    public override DateTimeOffset GetUtcNow() => DateTimeOffset.UtcNow + Offset;
}
