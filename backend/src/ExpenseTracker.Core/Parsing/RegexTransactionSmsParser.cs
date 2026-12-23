using System.Globalization;
using System.Text.RegularExpressions;
using ExpenseTracker.Core.Domain;

namespace ExpenseTracker.Core.Parsing;

/// <summary>
/// Rule-based parser for Indian bank, card and UPI transaction SMS.
/// Deterministic and fast; the AI step (later) only handles what this cannot.
/// </summary>
public sealed partial class RegexTransactionSmsParser : ITransactionSmsParser
{
    private const RegexOptions Opts = RegexOptions.IgnoreCase | RegexOptions.CultureInvariant;

    // Words that can never be a merchant name.
    private static readonly HashSet<string> NotAMerchant = new(StringComparer.OrdinalIgnoreCase)
    {
        "you", "your", "your a/c", "your account", "a/c", "ac", "account", "the", "beneficiary",
        "self", "card", "bank", "upi", "vpa", "mobile", "rs", "inr",
    };

    public ParsedTransaction? Parse(string sender, string body)
    {
        if (string.IsNullOrWhiteSpace(body))
        {
            return null;
        }

        var text = Whitespace().Replace(body, " ").Trim();

        if (NonTransactional().IsMatch(text))
        {
            return null;
        }

        // An OTP message carries a code and no completed-payment verb. Real debit SMS
        // often add "never share your OTP", so the word alone is not enough.
        if (OtpCode().IsMatch(text) && !CompletedWords().IsMatch(text))
        {
            return null;
        }

        // "Payment failed" is not money moving, but "refund for failed txn credited" is.
        if (FailureWords().IsMatch(text) && !RefundWords().IsMatch(text))
        {
            return null;
        }

        var balanceMatch = Balance().Match(text);
        decimal? balance = balanceMatch.Success ? ToDecimal(balanceMatch.Groups[1].Value) : null;

        // Blank out the balance phrase so its number is never taken as the amount.
        var amountText = balanceMatch.Success
            ? text.Remove(balanceMatch.Index, balanceMatch.Length).Insert(balanceMatch.Index, new string(' ', balanceMatch.Length))
            : text;

        var amount = ReadAmount(amountText);
        var type = ReadType(text);
        if (amount is null or <= 0 || type is null)
        {
            return null;
        }

        var vpa = ReadVpa(text);
        var merchant = ReadMerchant(text, type.Value) ?? MerchantFromVpa(vpa);

        return new ParsedTransaction
        {
            Amount = amount.Value,
            Type = type.Value,
            Channel = ReadChannel(text, vpa),
            Merchant = merchant,
            CounterpartyVpa = vpa,
            Bank = BankDirectory.FromSenderOrBody(sender, text),
            AccountLast4 = ReadAccount(text),
            ReferenceNumber = ReadReference(text),
            AvailableBalance = balance,
        };
    }

    private static decimal? ReadAmount(string text)
    {
        var m = CurrencyAmount().Match(text);
        if (!m.Success)
        {
            m = BareAmount().Match(text);
        }

        return m.Success ? ToDecimal(m.Groups[1].Value) : null;
    }

    /// <summary>The earliest debit or credit verb decides the direction.</summary>
    private static TransactionType? ReadType(string text)
    {
        var debit = DebitWords().Match(text);
        var credit = CreditWords().Match(text);

        return (debit.Success, credit.Success) switch
        {
            (true, false) => TransactionType.Debit,
            (false, true) => TransactionType.Credit,
            (true, true) => debit.Index <= credit.Index ? TransactionType.Debit : TransactionType.Credit,
            _ => null,
        };
    }

    private static PaymentChannel ReadChannel(string text, string? vpa)
    {
        if (AtmWords().IsMatch(text)) return PaymentChannel.Atm;
        if (vpa is not null || UpiWord().IsMatch(text)) return PaymentChannel.Upi;
        if (CardWord().IsMatch(text)) return PaymentChannel.Card;
        if (NetBankingWords().IsMatch(text)) return PaymentChannel.NetBanking;
        if (WalletWord().IsMatch(text)) return PaymentChannel.Wallet;
        return PaymentChannel.Unknown;
    }

    private static string? ReadVpa(string text)
    {
        var m = Vpa().Match(text);
        return m.Success ? m.Groups[1].Value.ToLowerInvariant() : null;
    }

    private static string? ReadAccount(string text)
    {
        var m = MaskedAccount().Match(text);
        if (!m.Success)
        {
            m = EndingDigits().Match(text);
        }

        if (!m.Success)
        {
            return null;
        }

        var digits = m.Groups[1].Value;
        return digits.Length > 4 ? digits[^4..] : digits;
    }

    private static string? ReadReference(string text)
    {
        var m = UpiPathReference().Match(text);
        if (!m.Success)
        {
            m = Reference().Match(text);
        }

        return m.Success ? m.Groups[1].Value : null;
    }

    private static string? ReadMerchant(string text, TransactionType type)
    {
        Regex[] patterns = type == TransactionType.Debit
            ? [UpiPathMerchant(), CardAtMerchant(), IciciCreditedMerchant(), ToMerchant(), InfoMerchant()]
            : [UpiPathMerchant(), FromMerchant(), InfoMerchant()];

        foreach (var pattern in patterns)
        {
            var m = pattern.Match(text);
            if (!m.Success)
            {
                continue;
            }

            var cleaned = CleanMerchant(m.Groups[1].Value);
            if (cleaned is not null)
            {
                return cleaned;
            }
        }

        return null;
    }

    private static string? CleanMerchant(string raw)
    {
        var value = raw.Trim(' ', '.', ',', ';', ':', '-', '/', '*', '(', ')');
        value = Whitespace().Replace(value, " ");

        if (value.Length < 2 || value.Length > 60) return null;
        if (!value.Any(char.IsLetter)) return null;
        if (NotAMerchant.Contains(value)) return null;
        if (LeadingNoise().IsMatch(value)) return null;

        // A VPA is kept in its own field; the merchant becomes its readable part.
        if (value.Contains('@'))
        {
            return MerchantFromVpa(value.ToLowerInvariant());
        }

        return value.ToUpperInvariant();
    }

    /// <summary>"dmart.avenue@ybl" → "DMART AVENUE". Opaque QR handles stay as-is.</summary>
    private static string? MerchantFromVpa(string? vpa)
    {
        if (vpa is null) return null;

        var local = vpa.Split('@')[0];
        var words = VpaSeparators().Replace(local, " ").Trim();
        return words.Any(char.IsLetter) ? words.ToUpperInvariant() : vpa;
    }

    private static decimal? ToDecimal(string value) =>
        decimal.TryParse(value.Replace(",", string.Empty), NumberStyles.Number, CultureInfo.InvariantCulture, out var d)
            ? d
            : null;

    // ---------- patterns ----------

    [GeneratedRegex(@"\s+")]
    private static partial Regex Whitespace();

    [GeneratedRegex(
        @"\bwill be (?:debited|credited|deducted)|\bis due\b|\bdue (?:date|on|by)\b|minimum (?:amount )?due|"
        + @"\bhas requested\b|\brequested (?:money|rs|inr)|collect request|payment request|\bpre-?approved\b|\bup ?to rs|\bupto rs|\bcashback of\b|"
        + @"\bmandate (?:is |has been )?(?:created|registered|set)|\bget (?:rs|inr|flat)",
        Opts)]
    private static partial Regex NonTransactional();

    [GeneratedRegex(
        @"\b(?:otp|one[\s-]?time[\s-]?password|verification code)\b.{0,60}?\b[0-9]{4,8}\b|\b[0-9]{4,8}\b.{0,60}?\b(?:otp|one[\s-]?time[\s-]?password|verification code)\b",
        Opts)]
    private static partial Regex OtpCode();

    [GeneratedRegex(@"\b(?:debited|credited|spent|withdrawn|deposited)\b", Opts)]
    private static partial Regex CompletedWords();

    [GeneratedRegex(@"\b(?:failed|declined|unsuccessful|rejected)\b", Opts)]
    private static partial Regex FailureWords();

    [GeneratedRegex(@"\b(?:refund(?:ed)?|reversed|reversal)\b", Opts)]
    private static partial Regex RefundWords();

    [GeneratedRegex(@"(?:\brs\.?|\binr|₹)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)", Opts)]
    private static partial Regex CurrencyAmount();

    [GeneratedRegex(@"\b(?:debited|credited)\s+(?:by|with|for)\s+([0-9][0-9,]*(?:\.[0-9]{1,2})?)", Opts)]
    private static partial Regex BareAmount();

    [GeneratedRegex(
        @"(?:avl\.?\s*bal(?:ance)?|avbl\.?\s*bal(?:ance)?|available\s+bal(?:ance)?|\bbal(?:ance)?)\s*(?:is|:|-)?\s*(?:rs\.?|inr|₹)?\s*:?\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)",
        Opts)]
    private static partial Regex Balance();

    [GeneratedRegex(@"\b(?:debited|debit(?! card)|spent|paid|sent|withdrawn|withdrawal|purchase|deducted|dr\.?)\b", Opts)]
    private static partial Regex DebitWords();

    [GeneratedRegex(@"\b(?:credited|received|deposited|refund(?:ed)?|reversed|reversal|cr\.?)\b|\bcredit\b(?!\s*card)", Opts)]
    private static partial Regex CreditWords();

    [GeneratedRegex(@"\batm\b|cash withdrawal|\bwithdrawn\b", Opts)]
    private static partial Regex AtmWords();

    [GeneratedRegex(@"\bupi\b|\bvpa\b", Opts)]
    private static partial Regex UpiWord();

    [GeneratedRegex(@"\bcard\b", Opts)]
    private static partial Regex CardWord();

    [GeneratedRegex(@"\b(?:neft|imps|rtgs|net ?banking|netbanking)\b", Opts)]
    private static partial Regex NetBankingWords();

    [GeneratedRegex(@"\bwallet\b", Opts)]
    private static partial Regex WalletWord();

    // VPA handles have no dot after the '@' part, which keeps e-mail addresses out.
    [GeneratedRegex(@"\b([a-z0-9][a-z0-9.\-_]{1,}@[a-z][a-z0-9]{1,})\b(?!\.[a-z])", Opts)]
    private static partial Regex Vpa();

    [GeneratedRegex(@"\b(?:a/?c|acct|account|card)\b\.?\s*(?:no\.?|number)?\s*(?:ending\s*(?:with|in)?)?\s*[:\-]?\s*[x*]+\s*([0-9]{3,6})\b", Opts)]
    private static partial Regex MaskedAccount();

    [GeneratedRegex(@"\bending\s*(?:with|in)?\s*([0-9]{4})\b", Opts)]
    private static partial Regex EndingDigits();

    [GeneratedRegex(@"\bupi[:/\-](?:p2[am]/|dr/|cr/)?([0-9]{9,})", Opts)]
    private static partial Regex UpiPathReference();

    [GeneratedRegex(
        @"(?:upi\s*ref(?:\.|erence)?(?:\s*no\.?)?|\bref(?:erence)?\s*(?:no\.?|number|id)?|refno|\butr(?:\s*no\.?)?|txn\s*(?:id|no\.?)|imps\s*ref(?:\s*no)?)\s*[:.#\-]?\s*([0-9]{6,22})",
        Opts)]
    private static partial Regex Reference();

    // Axis/HDFC style: "UPI/P2M/123456789012/DMART AVENUE/..."
    [GeneratedRegex(@"\bupi/(?:p2[am]|dr|cr)/[0-9]+/([^/]{2,40}?)(?:/|\s+(?:on|ref|avl|not\b)|$)", Opts)]
    private static partial Regex UpiPathMerchant();

    // Cards: "spent on HDFC Bank Card x1234 at AMAZON on 2026-12-15"
    [GeneratedRegex(@"\bat\s+([a-z0-9&'.\-* ]{2,40}?)\s*(?:\bon\b|\bvia\b|\busing\b|\bref|\btxn|\bavl|\.\s|\.$|,|$)", Opts)]
    private static partial Regex CardAtMerchant();

    // ICICI: "Acct XX123 debited for Rs 250.00 on 15-Dec-26; DMART AVENUE credited."
    [GeneratedRegex(@";\s*([a-z0-9&'.\-@ ]{2,40}?)\s+credited\b", Opts)]
    private static partial Regex IciciCreditedMerchant();

    // "trf to DMART Refno ..", "To SWIGGY On 15/12", "paid to dmart@ybl", "to VPA x@ybl"
    [GeneratedRegex(@"\b(?:trf to|transferred to|paid to|sent to|to vpa|to)\s+([a-z0-9&'.\-_@ ]{2,40}?)\s*(?:\bon\b|\bref|\brefno|\bupi\b|\bvia\b|\bfrom\b|\bavl|\bfor\b|\.\s|\.$|,|\(|$)", Opts)]
    private static partial Regex ToMerchant();

    // "received from JOHN DOE", "credited ... by VPA x@ybl", "Deposit by transfer from JOHN"
    [GeneratedRegex(@"\b(?:from vpa|by vpa|transfer from|received from|from)\s+([a-z0-9&'.\-_@ ]{2,40}?)\s*(?:\bon\b|\bref|\brefno|\bupi\b|\bvia\b|\bto\b|\bavl|\bin\b|\.\s|\.$|,|\(|$)", Opts)]
    private static partial Regex FromMerchant();

    [GeneratedRegex(@"\binfo[:\s]+(?:upi[-/])?([a-z0-9&'.\- ]{2,40}?)(?:\.|,|$)", Opts)]
    private static partial Regex InfoMerchant();

    [GeneratedRegex(@"^(?:your|you|a/?c|acct|account|card|rs\.?|inr|[0-9])\b", Opts)]
    private static partial Regex LeadingNoise();

    [GeneratedRegex(@"[._\-0-9]+")]
    private static partial Regex VpaSeparators();
}
