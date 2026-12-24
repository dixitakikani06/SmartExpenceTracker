/// Data shapes returned by the Expense Tracker API (see backend Contracts).
library;

enum TxnType { debit, credit }

TxnType _type(String v) => v == 'Credit' ? TxnType.credit : TxnType.debit;
double _num(dynamic v) => (v as num?)?.toDouble() ?? 0;
DateTime _date(String v) => DateTime.parse(v).toLocal();

class TransactionModel {
  TransactionModel({
    required this.id,
    required this.amount,
    required this.type,
    required this.channel,
    required this.occurredAt,
    required this.category,
    required this.categorySource,
    this.merchant,
    this.counterpartyVpa,
    this.bank,
    this.accountLast4,
    this.referenceNumber,
    this.availableBalance,
    this.note,
  });

  final String id;
  final double amount;
  final TxnType type;
  final String channel;
  final DateTime occurredAt;
  final String? merchant;
  final String? counterpartyVpa;
  final String? bank;
  final String? accountLast4;
  final String? referenceNumber;
  final double? availableBalance;
  final String category;
  final String categorySource;
  final String? note;

  bool get isDebit => type == TxnType.debit;

  String get displayName => merchant ?? counterpartyVpa ?? bank ?? 'Unknown';

  /// The SMS did not name the other side; the user can give it a name.
  bool get needsName => merchant == null || merchant!.trim().isEmpty;

  factory TransactionModel.fromJson(Map<String, dynamic> j) => TransactionModel(
        id: j['id'] as String,
        amount: _num(j['amount']),
        type: _type(j['type'] as String),
        channel: j['channel'] as String? ?? 'Unknown',
        occurredAt: _date(j['occurredAt'] as String),
        merchant: j['merchant'] as String?,
        counterpartyVpa: j['counterpartyVpa'] as String?,
        bank: j['bank'] as String?,
        accountLast4: j['accountLast4'] as String?,
        referenceNumber: j['referenceNumber'] as String?,
        availableBalance: (j['availableBalance'] as num?)?.toDouble(),
        category: j['category'] as String,
        categorySource: j['categorySource'] as String? ?? 'Default',
        note: j['note'] as String?,
      );
}

class CategoryTotal {
  CategoryTotal(this.category, this.amount, this.count, this.percent);
  final String category;
  final double amount;
  final int count;
  final double percent;

  factory CategoryTotal.fromJson(Map<String, dynamic> j) =>
      CategoryTotal(j['category'] as String, _num(j['amount']), j['count'] as int, _num(j['percent']));
}

class DailyTotal {
  DailyTotal(this.date, this.spent, this.received);
  final DateTime date;
  final double spent;
  final double received;

  factory DailyTotal.fromJson(Map<String, dynamic> j) =>
      DailyTotal(DateTime.parse(j['date'] as String), _num(j['spent']), _num(j['received']));
}

class MerchantTotal {
  MerchantTotal(this.merchant, this.category, this.amount, this.count);
  final String merchant;
  final String category;
  final double amount;
  final int count;

  factory MerchantTotal.fromJson(Map<String, dynamic> j) =>
      MerchantTotal(j['merchant'] as String, j['category'] as String, _num(j['amount']), j['count'] as int);
}

class MonthlyDashboard {
  MonthlyDashboard({
    required this.year,
    required this.month,
    required this.totalSpent,
    required this.totalReceived,
    required this.net,
    required this.transactionCount,
    required this.previousMonthSpent,
    required this.spendByCategory,
    required this.daily,
    required this.topMerchants,
    required this.recent,
  });

  final int year;
  final int month;
  final double totalSpent;
  final double totalReceived;
  final double net;
  final int transactionCount;
  final double previousMonthSpent;
  final List<CategoryTotal> spendByCategory;
  final List<DailyTotal> daily;
  final List<MerchantTotal> topMerchants;
  final List<TransactionModel> recent;

  /// Change in spend vs last month, as a fraction (0.12 = 12% more). Null when last month had none.
  double? get spendChange =>
      previousMonthSpent == 0 ? null : (totalSpent - previousMonthSpent) / previousMonthSpent;

  factory MonthlyDashboard.fromJson(Map<String, dynamic> j) => MonthlyDashboard(
        year: j['year'] as int,
        month: j['month'] as int,
        totalSpent: _num(j['totalSpent']),
        totalReceived: _num(j['totalReceived']),
        net: _num(j['net']),
        transactionCount: j['transactionCount'] as int,
        previousMonthSpent: _num(j['previousMonthSpent']),
        spendByCategory: _list(j['spendByCategory'], CategoryTotal.fromJson),
        daily: _list(j['daily'], DailyTotal.fromJson),
        topMerchants: _list(j['topMerchants'], MerchantTotal.fromJson),
        recent: _list(j['recent'], TransactionModel.fromJson),
      );
}

class MonthlyTrend {
  MonthlyTrend(this.year, this.month, this.spent, this.received);
  final int year;
  final int month;
  final double spent;
  final double received;

  factory MonthlyTrend.fromJson(Map<String, dynamic> j) =>
      MonthlyTrend(j['year'] as int, j['month'] as int, _num(j['spent']), _num(j['received']));
}

class PagedResult<T> {
  PagedResult(this.items, this.page, this.pageSize, this.totalCount);
  final List<T> items;
  final int page;
  final int pageSize;
  final int totalCount;

  bool get hasMore => page * pageSize < totalCount;
}

class SmsBatchResult {
  SmsBatchResult(this.received, this.created, this.alreadySynced, this.duplicateTransactions, this.notTransactional);
  final int received;
  final int created;
  final int alreadySynced;
  final int duplicateTransactions;
  final int notTransactional;

  factory SmsBatchResult.fromJson(Map<String, dynamic> j) => SmsBatchResult(
        j['received'] as int,
        j['created'] as int,
        j['alreadySynced'] as int,
        j['duplicateTransactions'] as int,
        j['notTransactional'] as int,
      );
}

List<T> _list<T>(dynamic raw, T Function(Map<String, dynamic>) f) =>
    (raw as List<dynamic>? ?? const []).map((e) => f(e as Map<String, dynamic>)).toList();
