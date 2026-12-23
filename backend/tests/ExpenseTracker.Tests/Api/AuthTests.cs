using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using ExpenseTracker.Core.Contracts;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace ExpenseTracker.Tests.Api;

[Collection(ApiCollection.Name)]
public sealed class AuthTests : IDisposable
{
    private readonly ApiFixture _api;
    private readonly HttpClient _client;
    private readonly string _phone = ApiFixture.NewPhone();

    public AuthTests(ApiFixture api)
    {
        _api = api;
        _client = api.CreateClient();
        Reset();
    }

    public void Dispose() => Reset();

    private void Reset()
    {
        _api.Clock.Offset = TimeSpan.Zero;
        _api.Sms.Fail = false;
    }

    private Task<HttpResponseMessage> Send(string? phone = null) =>
        _client.PostAsJsonAsync("/api/v1/auth/send-otp", new { phoneNumber = phone ?? _phone });

    private Task<HttpResponseMessage> Verify(string code) =>
        _client.PostAsJsonAsync("/api/v1/auth/verify-otp", new { phoneNumber = _phone, code });

    private Task<HttpResponseMessage> Refresh(string token) =>
        _client.PostAsJsonAsync("/api/v1/auth/refresh-token", new { refreshToken = token });

    private static async Task<string?> Detail(HttpResponseMessage r) => (await r.Content.ReadFromJsonAsync<ProblemDetails>())?.Detail;

    private static string WrongFor(string code) => code == "000000" ? "111111" : "000000";

    [Fact]
    public async Task First_sign_in_creates_the_account_and_the_next_one_reuses_it()
    {
        var (_, first) = await _api.SignInAsync(_phone);
        _api.Clock.Offset += TimeSpan.FromMinutes(2);
        var (_, second) = await _api.SignInAsync("+91 " + _phone[3..8] + "-" + _phone[8..]);

        Assert.True(first.IsNewUser);
        Assert.False(second.IsNewUser);
        Assert.Equal(first.User.Id, second.User.Id);
    }

    [Theory]
    [InlineData("9876543210")]
    [InlineData("+911234567890")]
    [InlineData("+14155550123")] // valid, but not in Otp:AllowedDialPrefixes
    [InlineData("hello")]
    public async Task Bad_or_disallowed_numbers_get_no_sms(string phone)
    {
        var before = _api.Sms.Count;
        Assert.Equal(HttpStatusCode.BadRequest, (await Send(phone)).StatusCode);
        Assert.Equal(before, _api.Sms.Count);
    }

    [Fact]
    public async Task Five_wrong_codes_block_even_the_right_one()
    {
        var code = await _api.RequestCodeAsync(_client, _phone);
        Assert.Contains("4 attempts left", await Detail(await Verify(WrongFor(code))));
        for (var i = 0; i < 4; i++) await Verify(WrongFor(code));

        Assert.Equal(HttpStatusCode.TooManyRequests, (await Verify(code)).StatusCode);
    }

    [Fact]
    public async Task Parallel_guesses_cannot_exceed_the_limit()
    {
        var code = await _api.RequestCodeAsync(_client, _phone);
        var results = await Task.WhenAll(Enumerable.Range(0, 20).Select(_ => Verify(WrongFor(code))));

        // Exactly five guesses were checked: four answers with attempts left, the rest refused.
        Assert.True(results.Count(r => r.StatusCode == HttpStatusCode.BadRequest) <= 4);
        Assert.Equal(HttpStatusCode.TooManyRequests, (await Verify(code)).StatusCode);
    }

    [Fact]
    public async Task Code_expires_after_five_minutes()
    {
        var code = await _api.RequestCodeAsync(_client, _phone);
        _api.Clock.Offset += TimeSpan.FromMinutes(5.1);
        Assert.Contains("expired", await Detail(await Verify(code)));
    }

    [Fact]
    public async Task Code_works_once()
    {
        var code = await _api.RequestCodeAsync(_client, _phone);
        Assert.Equal(HttpStatusCode.OK, (await Verify(code)).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await Verify(code)).StatusCode);
    }

    [Fact]
    public async Task Resend_waits_a_minute_and_is_capped_per_hour()
    {
        Assert.Equal(HttpStatusCode.OK, (await Send()).StatusCode);
        Assert.Equal(HttpStatusCode.TooManyRequests, (await Send()).StatusCode);

        for (var i = 0; i < 4; i++)
        {
            _api.Clock.Offset += TimeSpan.FromSeconds(61);
            Assert.Equal(HttpStatusCode.OK, (await Send()).StatusCode);
        }

        _api.Clock.Offset += TimeSpan.FromSeconds(61);
        Assert.Contains("an hour", await Detail(await Send()));

        _api.Clock.Offset += TimeSpan.FromHours(1);
        Assert.Equal(HttpStatusCode.OK, (await Send()).StatusCode);
    }

    [Fact]
    public async Task Simultaneous_requests_send_one_sms()
    {
        var before = _api.Sms.Count;
        await Task.WhenAll(Enumerable.Range(0, 8).Select(_ => Send()));
        Assert.Equal(before + 1, _api.Sms.Count);
    }

    [Fact]
    public async Task Sms_failure_is_reported_and_can_be_retried_at_once()
    {
        _api.Sms.Fail = true;
        Assert.Equal(HttpStatusCode.ServiceUnavailable, (await Send()).StatusCode);
        _api.Sms.Fail = false;
        Assert.Equal(HttpStatusCode.OK, (await Send()).StatusCode);
    }

    [Fact]
    public async Task Refresh_rotates_and_reusing_an_old_token_ends_the_session()
    {
        var (_, session) = await _api.SignInAsync(_phone);
        var old = session.Tokens.RefreshToken;

        var fresh = await (await Refresh(old)).Content.ReadFromJsonAsync<AuthTokensDto>();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", fresh!.AccessToken);
        Assert.Equal(HttpStatusCode.OK, (await _client.GetAsync("/api/v1/users/profile")).StatusCode);

        Assert.Equal(HttpStatusCode.Unauthorized, (await Refresh(old)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Refresh(fresh.RefreshToken)).StatusCode);
    }

    [Fact]
    public async Task Refresh_token_expires()
    {
        var (_, session) = await _api.SignInAsync(_phone);
        _api.Clock.Offset += TimeSpan.FromDays(7.1);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Refresh(session.Tokens.RefreshToken)).StatusCode);
    }

    [Fact]
    public async Task Logout_ends_only_this_device()
    {
        var (_, phoneA) = await _api.SignInAsync(_phone);
        _api.Clock.Offset += TimeSpan.FromMinutes(2);
        var (_, phoneB) = await _api.SignInAsync(_phone);

        var logout = await _client.PostAsJsonAsync("/api/v1/auth/logout", new { refreshToken = phoneA.Tokens.RefreshToken });
        Assert.Equal(HttpStatusCode.NoContent, logout.StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Refresh(phoneA.Tokens.RefreshToken)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await Refresh(phoneB.Tokens.RefreshToken)).StatusCode);
    }

    [Fact]
    public async Task Deactivated_user_gets_no_code_no_refresh_and_no_profile()
    {
        var (client, session) = await _api.SignInAsync(_phone);
        await _api.InDbAsync(db => db.Users.Where(u => u.Id == session.User.Id)
            .ExecuteUpdateAsync(s => s.SetProperty(u => u.IsActive, false)));

        Assert.Equal(HttpStatusCode.Forbidden, (await Send()).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Refresh(session.Tokens.RefreshToken)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync("/api/v1/users/profile")).StatusCode);
    }

    [Fact]
    public async Task Codes_and_refresh_tokens_are_stored_only_as_hashes()
    {
        var (_, session) = await _api.SignInAsync(_phone);
        var code = _api.Sms.LastCode(_phone);
        var challenge = await _api.InDbAsync(db => db.OtpChallenges.SingleAsync(c => c.UserId == session.User.Id));
        var token = await _api.InDbAsync(db => db.RefreshTokens.SingleAsync(t => t.UserId == session.User.Id));

        Assert.NotEqual(code, challenge.CodeHash);
        Assert.Equal(64, challenge.CodeHash.Length);
        Assert.NotEqual(session.Tokens.RefreshToken, token.TokenHash);
    }
}
