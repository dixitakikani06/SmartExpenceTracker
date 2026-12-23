using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using ExpenseTracker.Core.Contracts;

namespace ExpenseTracker.Tests.Api;

[Collection(ApiCollection.Name)]
public sealed class UserDataTests
{
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web) { Converters = { new JsonStringEnumConverter() } };
    private static readonly byte[] Png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4, 5, 6];
    private readonly ApiFixture _api;

    public UserDataTests(ApiFixture api)
    {
        _api = api;
        _api.Clock.Offset = TimeSpan.Zero;
    }

    private static async Task<SmsBatchResult> Upload(HttpClient client)
    {
        var response = await client.PostAsJsonAsync("/api/v1/sms/batch", new
        {
            deviceId = "test",
            messages = new[]
            {
                new
                {
                    sender = "AD-SBIUPI-S",
                    body = "Dear UPI user A/C X1234 debited by 1450.5 on date 15Dec26 trf to DMART AVENUE Refno 634598765432. -SBI",
                    receivedAt = "2026-12-15T10:15:00+05:30",
                },
            },
        });
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<SmsBatchResult>())!;
    }

    private static async Task<PagedResult<TransactionDto>> List(HttpClient client) =>
        (await client.GetFromJsonAsync<PagedResult<TransactionDto>>("/api/v1/transactions", Json))!;

    private static Task<MonthlyDashboardDto?> Month(HttpClient client) =>
        client.GetFromJsonAsync<MonthlyDashboardDto>("/api/v1/dashboard/monthly?year=2026&month=12", Json);

    private static MultipartFormDataContent Form(byte[] bytes)
    {
        var file = new ByteArrayContent(bytes);
        file.Headers.ContentType = new MediaTypeHeaderValue("image/png");
        return new MultipartFormDataContent { { file, "file", "me.png" } };
    }

    [Theory]
    [InlineData("/api/v1/transactions")]
    [InlineData("/api/v1/dashboard/monthly?year=2026&month=12")]
    [InlineData("/api/v1/categories")]
    [InlineData("/api/v1/users/profile")]
    [InlineData("/api/v1/users/profile/photo")]
    public async Task Everything_needs_a_signed_in_user(string path) =>
        Assert.Equal(HttpStatusCode.Unauthorized, (await _api.CreateClient().GetAsync(path)).StatusCode);

    [Fact]
    public async Task Each_user_sees_and_changes_only_their_own_expenses()
    {
        var (alice, _) = await _api.SignInAsync();
        var (bob, _) = await _api.SignInAsync();

        // The same SMS counts once per user, and re-sending it adds nothing.
        Assert.Equal(1, (await Upload(alice)).Created);
        Assert.Equal(1, (await Upload(alice)).AlreadySynced);
        Assert.Equal(0, (await List(bob)).TotalCount);
        Assert.Equal(0, (await Month(bob))!.TotalSpent);

        Assert.Equal(1, (await Upload(bob)).Created);
        Assert.Equal(1450.5m, (await Month(bob))!.TotalSpent);

        // Bob can neither open nor edit Alice's transaction.
        var aliceTxn = Assert.Single((await List(alice)).Items);
        Assert.Equal(HttpStatusCode.NotFound, (await bob.GetAsync($"/api/v1/transactions/{aliceTxn.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound,
            (await bob.PatchAsJsonAsync($"/api/v1/transactions/{aliceTxn.Id}", new { category = "Health" })).StatusCode);

        // "Always use this for this merchant" stays with the user who chose it.
        var bobTxn = Assert.Single((await List(bob)).Items);
        (await bob.PatchAsJsonAsync($"/api/v1/transactions/{bobTxn.Id}", new { category = "Health", applyToMerchant = true })).EnsureSuccessStatusCode();
        Assert.Equal("Health", Assert.Single((await List(bob)).Items).Category);
        Assert.Equal("Groceries", Assert.Single((await List(alice)).Items).Category);
    }

    [Fact]
    public async Task Profile_can_be_edited()
    {
        var (client, _) = await _api.SignInAsync();
        var put = await client.PutAsJsonAsync("/api/v1/users/profile", new { fullName = " Asha Patel ", email = "asha@example.com", country = "India" });
        put.EnsureSuccessStatusCode();
        (await client.PutAsJsonAsync("/api/v1/users/profile/biometric", new { isEnabled = true })).EnsureSuccessStatusCode();

        var profile = await client.GetFromJsonAsync<UserProfileDto>("/api/v1/users/profile");
        Assert.Equal("Asha Patel", profile!.FullName);
        Assert.Equal("asha@example.com", profile.Email);
        Assert.True(profile.IsBiometricEnabled);

        var bad = await client.PutAsJsonAsync("/api/v1/users/profile", new { fullName = "Asha", email = "not-an-email" });
        Assert.Equal(HttpStatusCode.BadRequest, bad.StatusCode);
    }

    [Fact]
    public async Task Photo_round_trips_and_stays_private()
    {
        var (alice, _) = await _api.SignInAsync();
        var (bob, _) = await _api.SignInAsync();

        (await alice.PostAsync("/api/v1/users/profile/photo", Form(Png))).EnsureSuccessStatusCode();
        var photo = await alice.GetAsync("/api/v1/users/profile/photo");
        Assert.Equal("image/png", photo.Content.Headers.ContentType!.MediaType);
        Assert.Equal(Png, await photo.Content.ReadAsByteArrayAsync());
        Assert.Equal(HttpStatusCode.NotFound, (await bob.GetAsync("/api/v1/users/profile/photo")).StatusCode);
    }

    [Fact]
    public async Task Photo_must_really_be_an_image()
    {
        var (client, _) = await _api.SignInAsync();
        var response = await client.PostAsync("/api/v1/users/profile/photo", Form("<script>alert(1)</script>"u8.ToArray()));
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }
}
