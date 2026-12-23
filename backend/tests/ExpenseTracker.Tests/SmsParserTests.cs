using ExpenseTracker.Core.Categorization;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Core.Parsing;

namespace ExpenseTracker.Tests;

public class SmsParserTests
{
    private readonly RegexTransactionSmsParser _parser = new();
    private readonly RuleBasedCategorizer _categorizer = new();
    private static readonly Dictionary<string, string> NoRules = [];

    public static TheoryData<string, string, decimal, TransactionType, string?, string> Debits => new()
    {
        // sender, body, amount, type, merchant, category
        {
            "VM-HDFCBK",
            "Sent Rs.250.00 From HDFC Bank A/C *1234 To SWIGGY On 15/12/26 Ref 634512345678 Not You? Call 18002586161/SMS BLOCK UPI to 7308080808",
            250.00m, TransactionType.Debit, "SWIGGY", Categories.FoodAndDining
        },
        {
            "AD-SBIUPI-S",
            "Dear UPI user A/C X1234 debited by 1450.5 on date 15Dec26 trf to DMART AVENUE Refno 634598765432. If not u? call 1800111109. -SBI",
            1450.50m, TransactionType.Debit, "DMART AVENUE", Categories.Groceries
        },
        {
            "JD-ICICIT-S",
            "ICICI Bank Acct XX123 debited for Rs 899.00 on 15-Dec-26; ZOMATO LIMITED credited. UPI:634511112222. Call 18002662 for dispute. SMS BLOCK 123 to 9215676766.",
            899.00m, TransactionType.Debit, "ZOMATO LIMITED", Categories.FoodAndDining
        },
        {
            "AX-AXISBK-S",
            "INR 2,340.00 debited A/c no. XX4321 15-12-26, 10:11:12 UPI/P2M/634500001111/BIGBASKET Not you? SMS BLOCKUPI Cust ID to 919951860002 Axis Bank",
            2340.00m, TransactionType.Debit, "BIGBASKET", Categories.Groceries
        },
        {
            "VK-KOTAKB",
            "Sent Rs.120.00 from Kotak Bank AC X9876 to uber.india@ybl on 15-12-26.UPI Ref 634522223333. Not you, https://kotak.com/KBANKT/Fraud",
            120.00m, TransactionType.Debit, "UBER INDIA", Categories.Transport
        },
        {
            "VM-HDFCBK",
            "Rs.1,299.00 spent on HDFC Bank Card x5678 at AMAZON PAY INDIA on 2026-12-14:10:20:30 Avl Lmt: Rs.85,000.00 Not you? Call 18002586161",
            1299.00m, TransactionType.Debit, "AMAZON PAY INDIA", Categories.Shopping
        },
        {
            "AD-SBIINB",
            "Rs 2000.00 withdrawn at SBI ATM S1NW000123 from A/c XX1234 on 15Dec26 Txn# 1234. Avl Bal Rs 15,230.50. If not done by you call 1800111109",
            2000.00m, TransactionType.Debit, null, Categories.CashWithdrawal
        },
    };

    [Theory]
    [MemberData(nameof(Debits))]
    public void Parses_debit_messages(string sender, string body, decimal amount, TransactionType type, string? merchant, string category)
    {
        var parsed = _parser.Parse(sender, body);

        Assert.NotNull(parsed);
        Assert.Equal(amount, parsed.Amount);
        Assert.Equal(type, parsed.Type);
        if (merchant is not null)
        {
            Assert.Equal(merchant, parsed.Merchant);
        }

        Assert.Equal(category, _categorizer.Categorize(parsed, body, NoRules).Category);
    }

    [Fact]
    public void Reads_account_reference_balance_and_bank()
    {
        const string body = "Dear UPI user A/C X1234 debited by 1450.5 on date 15Dec26 trf to DMART AVENUE Refno 634598765432. Avl Bal Rs 10,000.25 -SBI";

        var parsed = _parser.Parse("AD-SBIUPI-S", body)!;

        Assert.Equal("1234", parsed.AccountLast4);
        Assert.Equal("634598765432", parsed.ReferenceNumber);
        Assert.Equal(10000.25m, parsed.AvailableBalance);
        Assert.Equal("SBI", parsed.Bank);
        Assert.Equal(PaymentChannel.Upi, parsed.Channel);
    }

    [Fact]
    public void Balance_is_never_mistaken_for_the_amount()
    {
        const string body = "Avl Bal INR 50,000.00. INR 300.00 debited from A/c XX1111 to dmart@ybl. UPI Ref 634500009999";

        var parsed = _parser.Parse("VM-HDFCBK", body)!;

        Assert.Equal(300.00m, parsed.Amount);
        Assert.Equal(50000.00m, parsed.AvailableBalance);
    }

    [Fact]
    public void Parses_upi_credit_from_a_person()
    {
        const string body = "Rs.500.00 credited to HDFC Bank A/c XX1234 on 15-12-26 from VPA 9876543210@ybl (UPI 634577778888)";

        var parsed = _parser.Parse("VM-HDFCBK", body)!;

        Assert.Equal(TransactionType.Credit, parsed.Type);
        Assert.Equal(500.00m, parsed.Amount);
        Assert.Equal("9876543210@ybl", parsed.CounterpartyVpa);
        Assert.Equal(Categories.Transfers, _categorizer.Categorize(parsed, body, NoRules).Category);
    }

    [Fact]
    public void Refund_for_failed_payment_is_a_credit_not_ignored()
    {
        const string body = "Refund of Rs 899.00 for failed transaction has been credited to your A/c XX1234. Ref 634511112222";

        var parsed = _parser.Parse("VM-HDFCBK", body)!;

        Assert.Equal(TransactionType.Credit, parsed.Type);
        Assert.Equal(Categories.Refund, _categorizer.Categorize(parsed, body, NoRules).Category);
    }

    [Theory]
    [InlineData("VM-HDFCBK", "123456 is the OTP for txn of INR 2,500.00 at AMAZON on HDFC Bank card ending 5678. Valid till 10:30. Do not share OTP.")]
    [InlineData("VM-HDFCBK", "Your HDFC Bank Credit Card bill of Rs 12,340.00 is due on 20-12-26. Minimum amount due Rs 620.00")]
    [InlineData("AX-PHONPE", "RAHUL has requested money of Rs 500 from you on PhonePe. Pay now.")]
    [InlineData("VM-HDFCBK", "Txn of Rs 450.00 on HDFC Bank card x5678 at SWIGGY failed due to insufficient balance.")]
    [InlineData("VM-AIRTEL", "Get flat Rs 100 cashback on your next recharge. Offer valid till Sunday!")]
    [InlineData("AD-SBIINB", "Your A/c XX1234 will be debited with Rs 5,000 on 20-12-26 towards SIP.")]
    public void Ignores_non_transactions(string sender, string body)
    {
        Assert.Null(_parser.Parse(sender, body));
    }

    [Fact]
    public void Debit_with_never_share_otp_footer_is_still_parsed()
    {
        const string body = "Rs.640.00 debited from A/c XX7788 on 15-12-26 to blinkit@ybl. UPI Ref 634500004444. Never share your OTP/PIN with anyone.";

        var parsed = _parser.Parse("AX-IDFCFB-S", body);

        Assert.NotNull(parsed);
        Assert.Equal(640.00m, parsed.Amount);
        Assert.Equal(Categories.Groceries, _categorizer.Categorize(parsed, body, NoRules).Category);
    }

    [Fact]
    public void Users_saved_rule_beats_keyword_rules()
    {
        const string body = "Sent Rs.250.00 From HDFC Bank A/C *1234 To SWIGGY On 15/12/26 Ref 634512345678";
        var parsed = _parser.Parse("VM-HDFCBK", body)!;
        var rules = new Dictionary<string, string> { ["swiggy"] = Categories.Groceries };

        var result = _categorizer.Categorize(parsed, body, rules);

        Assert.Equal(Categories.Groceries, result.Category);
        Assert.Equal(CategorySource.UserRule, result.Source);
    }

    [Fact]
    public void Credit_card_bill_payment_is_kept_out_of_spending()
    {
        const string body = "Rs 12,340.00 debited from A/c XX1234 towards HDFC Bank Credit Card payment. Ref 634500001234";
        var parsed = _parser.Parse("VM-HDFCBK", body)!;

        var category = _categorizer.Categorize(parsed, body, NoRules).Category;

        Assert.Equal(Categories.CreditCardPayment, category);
        Assert.True(Categories.IsInternalMovement(category));
    }
}
