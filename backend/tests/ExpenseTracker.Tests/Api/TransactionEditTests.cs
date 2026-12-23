using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using ExpenseTracker.Core.Contracts;
using ExpenseTracker.Core.Domain;
using Microsoft.EntityFrameworkCore;

namespace ExpenseTracker.Tests.Api;

[Collection(ApiCollection.Name)]
public sealed class TransactionEditTests
{
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web) { Converters = { new JsonStringEnumConverter() } };
    private const string ShopVpa = "qr.47812@okaxis";
    private readonly ApiFixture _api;
    private int _nextRef;

    public TransactionEditTests(ApiFixture api)
    {
        _api = api;
        _api.Clock.Offset = TimeSpan.Zero;
    }

    private string UpiSms(string vpa, decimal amount) =>
        $"Sent Rs.{amount:0.00} from Kotak Bank AC X9876 to {vpa} on 15-12-26.UPI Ref 6345{Interlocked.Increment(ref _nextRef):D8}. Not you, https://kotak.com/KBANKT/Fraud";

    private static async Task Upload(HttpClient client, params string[] bodies)
    {
        var start = DateTimeOffset.Parse("2026-12-15T10:00:00+05:30");
        var response = await client.PostAsJsonAsync("/api/v1/sms/batch", new
        {
            deviceId = "test",
            messages = bodies.Select((body, i) => new { sender = "VK-KOTAKB", body, receivedAt = start.AddMinutes(i) }),
        });
        response.EnsureSuccessStatusCode();
        Assert.Equal(bodies.Length, (await response.Content.ReadFromJsonAsync<SmsBatchResult>())!.Created);
    }

    private static async Task<List<TransactionDto>> List(HttpClient client) =>
        (await client.GetFromJsonAsync<PagedResult<TransactionDto>>("/api/v1/transactions?pageSize=100", Json))!.Items.ToList();

    private static async Task<UpdateTransactionResult> Patch(HttpClient client, Guid id, object body)
    {
        var response = await client.PatchAsJsonAsync($"/api/v1/transactions/{id}", body);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<UpdateTransactionResult>(Json))!;
    }

    [Fact]
    public async Task Renaming_titles_the_transaction_and_every_other_one_from_that_upi_id()
    {
        var (client, session) = await _api.SignInAsync();
        await Upload(client, UpiSms(ShopVpa, 40), UpiSms(ShopVpa, 60), UpiSms("other.shop@ybl", 99));
        var shop = (await List(client)).Where(t => t.CounterpartyVpa == ShopVpa).ToList();
        Assert.All(shop, t => Assert.Equal("QR", t.Merchant));

        var result = await Patch(client, shop[0].Id, new { merchant = "  Ramesh Tea Stall  " });

        Assert.Equal("Ramesh Tea Stall", result.Transaction.Merchant);
        Assert.Equal(1, result.OtherTransactionsUpdated);
        var after = await List(client);
        Assert.All(after.Where(t => t.CounterpartyVpa == ShopVpa), t => Assert.Equal("Ramesh Tea Stall", t.Merchant));
        Assert.Equal("OTHER SHOP", after.Single(t => t.CounterpartyVpa == "other.shop@ybl").Merchant);

        var alias = await _api.InDbAsync(db => db.MerchantAliases.IgnoreQueryFilters().SingleAsync(a => a.UserId == session.User.Id));
        Assert.Equal((ShopVpa, "Ramesh Tea Stall"), (alias.VpaKey, alias.Name));
    }

    [Fact]
    public async Task Rename_with_apply_off_changes_only_this_transaction()
    {
        var (client, _) = await _api.SignInAsync();
        await Upload(client, UpiSms(ShopVpa, 40), UpiSms(ShopVpa, 60));
        var first = (await List(client))[0];

        var result = await Patch(client, first.Id, new { merchant = "Just this one", applyToMerchant = false });

        Assert.Equal(0, result.OtherTransactionsUpdated);
        Assert.Single(await List(client), t => t.Merchant == "Just this one");
    }

    [Fact]
    public async Task Rename_and_category_together_count_each_other_transaction_once()
    {
        var (client, _) = await _api.SignInAsync();
        await Upload(client, UpiSms(ShopVpa, 40), UpiSms(ShopVpa, 60));
        var first = (await List(client))[0];

        var result = await Patch(client, first.Id, new { merchant = "Ramesh Tea Stall", category = Categories.FoodAndDining });

        Assert.Equal(1, result.OtherTransactionsUpdated);
        Assert.Equal(CategorySource.User, result.Transaction.CategorySource);
        var other = (await List(client)).Single(t => t.Id != first.Id);
        Assert.Equal(("Ramesh Tea Stall", Categories.FoodAndDining, CategorySource.UserRule), (other.Merchant, other.Category, other.CategorySource));
    }

    [Fact]
    public async Task New_sms_from_a_named_upi_id_gets_the_name_and_the_rule_for_that_name()
    {
        var (client, _) = await _api.SignInAsync();

        // A rule saved under a name (this SMS has no UPI ID) ...
        await Upload(client, "Dear UPI user A/C X1234 debited by 50.0 on date 15Dec26 trf to RAMESH TEA Refno 634598700001. -SBI");
        var named = Assert.Single(await List(client));
        Assert.Null(named.CounterpartyVpa);
        await Patch(client, named.Id, new { category = Categories.FoodAndDining });

        // ... applies to a UPI ID once the user gives it that name.
        await Upload(client, UpiSms(ShopVpa, 40));
        var upi = (await List(client)).Single(t => t.CounterpartyVpa == ShopVpa);
        Assert.Equal(Categories.Other, upi.Category);
        await Patch(client, upi.Id, new { merchant = "Ramesh Tea" });

        await Upload(client, UpiSms(ShopVpa.ToUpperInvariant(), 70));
        var fresh = (await List(client)).Single(t => t.Amount == 70);
        Assert.Equal(("Ramesh Tea", Categories.FoodAndDining, CategorySource.UserRule), (fresh.Merchant, fresh.Category, fresh.CategorySource));
    }

    [Fact]
    public async Task Merchant_longer_than_100_characters_is_rejected()
    {
        var (client, _) = await _api.SignInAsync();
        await Upload(client, UpiSms(ShopVpa, 40));
        var txn = Assert.Single(await List(client));

        var response = await client.PatchAsJsonAsync($"/api/v1/transactions/{txn.Id}", new { merchant = new string('a', 101) });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("QR", Assert.Single(await List(client)).Merchant);
    }

    [Fact]
    public async Task Blank_merchant_leaves_the_title_unchanged()
    {
        var (client, _) = await _api.SignInAsync();
        await Upload(client, UpiSms(ShopVpa, 40));
        var txn = Assert.Single(await List(client));

        var result = await Patch(client, txn.Id, new { merchant = "   ", note = "tea" });

        Assert.Equal(("QR", "tea"), (result.Transaction.Merchant, result.Transaction.Note));
    }
}
