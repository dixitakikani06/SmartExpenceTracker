import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../sms/sync_service.dart';

/// State for the dashboard: the selected month, its data, and SMS sync.
class DashboardController extends ChangeNotifier {
  DashboardController(this._api, this._sync) {
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  final ApiClient _api;
  final SyncService _sync;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // The user may sign out while a request is still running.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  late DateTime _month;
  MonthlyDashboard? data;
  List<MonthlyTrend> trend = const [];
  bool loading = false;
  String? error;

  bool syncing = false;
  String? syncStatus;

  DateTime get month => _month;
  bool get isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _api.monthly(_month.year, _month.month),
        _api.trend(months: 6),
      ]);
      data = results[0] as MonthlyDashboard;
      trend = results[1] as List<MonthlyTrend>;
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> previousMonth() => _goTo(DateTime(_month.year, _month.month - 1));

  Future<void> nextMonth() async {
    if (!isCurrentMonth) await _goTo(DateTime(_month.year, _month.month + 1));
  }

  Future<void> _goTo(DateTime month) {
    _month = month;
    data = null;
    return load();
  }

  /// Reads new SMS, uploads them, then refreshes. Returns a message for the user.
  Future<String> syncSms() async {
    if (syncing) return 'Sync already running.';
    syncing = true;
    syncStatus = 'Starting…';
    notifyListeners();
    try {
      final report = await _sync.sync(onProgress: (s) {
        syncStatus = s;
        notifyListeners();
      });
      await load();
      return report.summary;
    } catch (e) {
      return e.toString();
    } finally {
      syncing = false;
      syncStatus = null;
      notifyListeners();
    }
  }
}
