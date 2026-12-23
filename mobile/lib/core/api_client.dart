import 'api_constants.dart';
import 'http_transport.dart';
import 'models.dart';
import 'session/authorized_client.dart';

export 'http_transport.dart' show ApiException;

/// The signed-in user's expenses.
class ApiClient {
  ApiClient(this._client);

  final AuthorizedClient _client;

  Future<SmsBatchResult> uploadSms(String deviceId, List<Map<String, dynamic>> messages) async {
    final json = await _send('POST', ApiConstants.smsBatch, body: {'deviceId': deviceId, 'messages': messages});
    return SmsBatchResult.fromJson(json as Map<String, dynamic>);
  }

  Future<MonthlyDashboard> monthly(int year, int month) async {
    final json = await _send('GET', ApiConstants.dashboardMonthly, query: {'year': '$year', 'month': '$month'});
    return MonthlyDashboard.fromJson(json as Map<String, dynamic>);
  }

  Future<List<MonthlyTrend>> trend({int months = 6}) async {
    final json = await _send('GET', ApiConstants.dashboardTrend, query: {'months': '$months'});
    return (json as List<dynamic>).map((e) => MonthlyTrend.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<String>> categories() async {
    final json = await _send('GET', ApiConstants.categories);
    return (json as List<dynamic>).cast<String>();
  }

  Future<PagedResult<TransactionModel>> transactions({
    DateTime? from,
    DateTime? to,
    String? category,
    String? type,
    String? search,
    int page = 1,
    int pageSize = 30,
  }) async {
    String d(DateTime v) =>
        '${v.year.toString().padLeft(4, '0')}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}';

    final json = await _send('GET', ApiConstants.transactions, query: {
      if (from != null) 'from': d(from),
      if (to != null) 'to': d(to),
      'category': ?category,
      'type': ?type,
      if (search != null && search.isNotEmpty) 'search': search,
      'page': '$page',
      'pageSize': '$pageSize',
    }) as Map<String, dynamic>;

    return PagedResult(
      (json['items'] as List<dynamic>).map((e) => TransactionModel.fromJson(e as Map<String, dynamic>)).toList(),
      json['page'] as int,
      json['pageSize'] as int,
      json['totalCount'] as int,
    );
  }

  /// Returns the updated transaction and how many other transactions of the same merchant changed too.
  Future<(TransactionModel, int)> updateTransaction(
    String id, {
    String? merchant,
    String? category,
    String? note,
    bool applyToMerchant = true,
  }) async {
    final json = await _send('PATCH', ApiConstants.transaction(id), body: {
      'merchant': ?merchant,
      'category': ?category,
      'note': ?note,
      'applyToMerchant': applyToMerchant,
    }) as Map<String, dynamic>;
    return (
      TransactionModel.fromJson(json['transaction'] as Map<String, dynamic>),
      json['otherTransactionsUpdated'] as int,
    );
  }

  Future<dynamic> _send(String method, String path, {Map<String, String>? query, Object? body}) async =>
      (await _client.send(ApiRequest(method, path, query: query, json: body))).json;
}
