using System.Text.RegularExpressions;
using ExpenseTracker.Core.Domain;
using ExpenseTracker.Core.Parsing;

namespace ExpenseTracker.Core.Categorization;

/// <summary>
/// Categorizes with, in order: the user's own corrections, SMS-level signals
/// (ATM, refund, card bill, EMI), then a merchant keyword list.
/// Whatever stays "Other" is what the AI step will look at later.
/// </summary>
public sealed partial class RuleBasedCategorizer : ITransactionCategorizer
{
    private const RegexOptions Opts = RegexOptions.IgnoreCase | RegexOptions.CultureInvariant;

    // Order matters: the first matching group wins (Instamart before Swiggy).
    private static readonly (string Category, string[] Keywords)[] KeywordGroups =
    [
        (Categories.Groceries, [
            "dmart", "d mart", "avenue supermarts", "avenue supermart", "bigbasket", "big basket", "bbnow", "blinkit",
            "grofers", "zepto", "jiomart", "reliance fresh", "reliance smart", "smart bazaar", "more retail",
            "more supermarket", "spencers", "spencer", "star bazaar", "natures basket", "instamart", "swiggy instamart",
            "dunzo", "milkbasket", "country delight", "kirana", "grocery", "groceries", "supermarket", "provision",
            "vegetables", "fruits",
        ]),
        (Categories.FoodAndDining, [
            "swiggy", "zomato", "eatsure", "dominos", "domino", "pizza hut", "mcdonalds", "mcdonald", "kfc",
            "burger king", "starbucks", "cafe coffee day", "chaayos", "haldiram", "haldirams", "barbeque nation",
            "behrouz", "faasos", "box8", "restaurant", "cafe", "bakery", "dhaba", "sweets", "food", "foods",
            "biryani", "kitchen",
        ]),
        (Categories.Fuel, [
            "petrol", "petroleum", "hpcl", "bpcl", "indian oil", "iocl", "shell", "nayara", "fuel", "filling station",
            "service station",
        ]),
        (Categories.Transport, [
            "uber", "ola cabs", "olacabs", "ani technologies", "rapido", "namma yatri", "blusmart", "metro", "dmrc",
            "bmtc", "fastag", "parking", "toll",
        ]),
        (Categories.Travel, [
            "irctc", "makemytrip", "goibibo", "cleartrip", "yatra", "easemytrip", "ixigo", "indigo", "interglobe",
            "air india", "vistara", "spicejet", "akasa", "redbus", "abhibus", "oyo", "airbnb", "booking com", "hotel",
            "hotels", "resort",
        ]),
        (Categories.MobileAndInternet, [
            "airtel", "jio", "reliance jio", "vodafone", "vodafone idea", "bsnl", "act fibernet", "hathway",
            "excitel", "tata play", "tatasky", "tata sky", "dish tv", "d2h", "recharge",
        ]),
        (Categories.BillsAndUtilities, [
            "electricity", "bescom", "msedcl", "mahadiscom", "tata power", "adani electricity", "torrent power",
            "bses", "tneb", "pgvcl", "ugvcl", "dgvcl", "mgvcl", "water bill", "indane", "bharat gas", "bharatgas",
            "hp gas", "mahanagar gas", "igl", "gujarat gas", "adani gas", "piped gas", "bbps", "billdesk",
            "municipal", "property tax", "maintenance", "society",
        ]),
        (Categories.Shopping, [
            "amazon", "amazon pay", "flipkart", "myntra", "ajio", "meesho", "nykaa", "tata cliq", "snapdeal",
            "decathlon", "ikea", "croma", "reliance digital", "vijay sales", "lifestyle", "westside", "pantaloons",
            "max fashion", "zudio", "reliance trends", "shoppers stop", "lenskart", "firstcry", "apple", "mall",
        ]),
        (Categories.Entertainment, [
            "netflix", "hotstar", "disney", "prime video", "spotify", "youtube", "google play", "bookmyshow",
            "pvr", "inox", "cinepolis", "sonyliv", "zee5", "jiocinema", "jiohotstar", "gaana", "steam", "playstation",
        ]),
        (Categories.Health, [
            "apollo", "pharmeasy", "netmeds", "1mg", "tata 1mg", "medplus", "pharmacy", "chemist", "medical",
            "medicals", "hospital", "clinic", "diagnostic", "diagnostics", "pathology", "practo", "cult fit",
            "cultfit", "gym", "fitness",
        ]),
        (Categories.Education, [
            "udemy", "coursera", "byjus", "unacademy", "upgrad", "vedantu", "physicswallah", "school", "college",
            "university", "tuition", "academy", "institute",
        ]),
        (Categories.Rent, ["rent", "nobroker", "nestaway", "house rent"]),
        (Categories.Insurance, [
            "lic", "insurance", "policybazaar", "acko", "go digit", "hdfc life", "icici pru", "icici prudential",
            "star health", "max life", "bajaj allianz", "tata aig", "niva bupa",
        ]),
        (Categories.Investments, [
            "zerodha", "groww", "upstox", "angel one", "angelone", "kuvera", "mutual fund", "mutual funds", "sip",
            "nps", "ppf", "indmoney", "smallcase", "paytm money", "etmoney", "icclzerodha", "nse clearing",
            "bse", "cdsl", "nsdl",
        ]),
        (Categories.EmiAndLoans, [
            "emi", "loan", "bajaj finserv", "bajaj finance", "home credit", "kreditbee", "moneyview", "navi",
            "lendingkart", "tata capital", "hdb financial",
        ]),
    ];

    // Keywords are matched as whole words, so "ola" never matches "motorola".
    private static readonly (string Category, Regex Pattern)[] CompiledGroups =
        KeywordGroups
            .Select(g => (g.Category, new Regex(
                @"\b(?:" + string.Join("|", g.Keywords.Select(Regex.Escape)) + @")\b",
                Opts | RegexOptions.Compiled)))
            .ToArray();

    public CategoryResult Categorize(ParsedTransaction parsed, string smsBody, IReadOnlyDictionary<string, string> userRules)
    {
        var key = MerchantKey.From(parsed.Merchant, parsed.CounterpartyVpa);
        if (key is not null && userRules.TryGetValue(key, out var userCategory))
        {
            return new(userCategory, CategorySource.UserRule);
        }

        // A rule saved under the merchant name still applies when this SMS also carries a VPA.
        var nameKey = MerchantKey.From(parsed.Merchant, null);
        if (nameKey is not null && nameKey != key && userRules.TryGetValue(nameKey, out userCategory))
        {
            return new(userCategory, CategorySource.UserRule);
        }

        var signal = FromSmsSignals(parsed, smsBody);
        if (signal is not null)
        {
            return new(signal, CategorySource.Rule);
        }

        var haystack = Normalize($"{parsed.Merchant} {parsed.CounterpartyVpa?.Split('@')[0]}");
        foreach (var (category, pattern) in CompiledGroups)
        {
            if (pattern.IsMatch(haystack))
            {
                return new(category, CategorySource.Rule);
            }
        }

        if (parsed.Type == TransactionType.Credit)
        {
            return new(Categories.Transfers, CategorySource.Default);
        }

        // Checked after merchants, so an auto-debit to a fund house stays "Investments".
        if (EmiSignal().IsMatch(smsBody))
        {
            return new(Categories.EmiAndLoans, CategorySource.Rule);
        }

        // Money sent to a mobile-number UPI ID is almost always a person, not a shop.
        if (parsed.CounterpartyVpa is not null && PhoneVpa().IsMatch(parsed.CounterpartyVpa))
        {
            return new(Categories.Transfers, CategorySource.Rule);
        }

        return new(Categories.Other, CategorySource.Default);
    }

    private static string? FromSmsSignals(ParsedTransaction parsed, string body)
    {
        if (parsed.Type == TransactionType.Credit)
        {
            if (RefundSignal().IsMatch(body)) return Categories.Refund;
            if (CardBillReceived().IsMatch(body)) return Categories.CreditCardPayment;
            if (SalarySignal().IsMatch(body)) return Categories.Income;
            return null;
        }

        if (parsed.Channel == PaymentChannel.Atm) return Categories.CashWithdrawal;
        if (CardBillPaid().IsMatch(body)) return Categories.CreditCardPayment;
        return null;
    }

    private static string Normalize(string value) =>
        NonAlphanumeric().Replace(value.ToLowerInvariant(), " ").Trim();

    [GeneratedRegex(@"[^a-z0-9]+")]
    private static partial Regex NonAlphanumeric();

    [GeneratedRegex(@"^(?:\+?91)?[6-9][0-9]{9}@", Opts)]
    private static partial Regex PhoneVpa();

    [GeneratedRegex(@"\b(?:refund(?:ed)?|reversed|reversal|cashback)\b", Opts)]
    private static partial Regex RefundSignal();

    [GeneratedRegex(@"\bsal(?:ary)?\b|\binterest (?:credited|paid)\b|\bdividend\b", Opts)]
    private static partial Regex SalarySignal();

    [GeneratedRegex(@"payment\b.{0,60}\breceived\b.{0,60}\bcredit card\b|\bcredit card\b.{0,60}\bpayment\b.{0,40}\breceived\b", Opts)]
    private static partial Regex CardBillReceived();

    [GeneratedRegex(@"\b(?:credit card (?:bill|payment|dues)|cc (?:bill|payment)|towards (?:your )?(?:\w+ )?credit card|cred club|cred\b)", Opts)]
    private static partial Regex CardBillPaid();

    [GeneratedRegex(@"\b(?:emi|loan (?:a/?c|account|repayment)|ach d|nach|e-?mandate)\b", Opts)]
    private static partial Regex EmiSignal();
}
