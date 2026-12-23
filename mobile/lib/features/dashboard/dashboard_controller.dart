import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/settings_store.dart';
import '../sms/sms_reader.dart';
import '../sms/sync_service.dart';

/// State for the signed-in part of the app: the selected month and its data, and
/// keeping it in step with the phone's bank SMS.
///
/// - New bank SMS arriving while the app is open are saved at once ([SyncService.uploadIncoming]).
/// - Opening or returning to the app reads only SMS newer than the last ones read.
/// - The sync button does the same on request, and asks for the SMS permission first.
class DashboardController extends ChangeNotifier {
  DashboardController(this._api, this._sync, this._progress) {
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  final ApiClient _api;
  final SyncService _sync;
  final SyncProgress _progress;

  StreamSubscription<List<InboxSms>>? _incoming;
  final _notices = StreamController<String>.broadcast();
  bool _disposed = false;

  late DateTime _month;
  MonthlyDashboard? data;
  List<MonthlyTrend> trend = const [];
  bool loading = false;
  String? error;

  bool syncing = false;
  String? syncStatus;

  /// Goes up whenever stored data changes, so open lists know to reload.
  int revision = 0;

  /// Short messages for the user ("1 new payment added").
  Stream<String> get notices => _notices.stream;

  DateTime get month => _month;
  bool get isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  /// False until the user has read their inbox once.
  bool get hasSynced => _sync.hasSynced;
  DateTime? get lastSyncedAt => _progress.lastRun;

  @override
  void dispose() {
    _disposed = true;
    _incoming?.cancel();
    _notices.close();
    super.dispose();
  }

  // The user may sign out while a request is still running.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  /// Loads the screen, then catches up with SMS and starts listening for new ones.
  Future<void> start() async {
    _incoming ??= _sync.incoming.listen(_onIncoming, onError: (_) {});
    await load();
    await catchUp();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([_api.monthly(_month.year, _month.month), _api.trend(months: 6)]);
      data = results[0] as MonthlyDashboard;
      trend = results[1] as List<MonthlyTrend>;
      revision++;
    } on ApiException catch (e) {
      error = e.message;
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

  /// Reads SMS that arrived since the last sync, without prompting. Does nothing
  /// before the first sync or without the SMS permission.
  Future<void> catchUp() async {
    if (syncing || !_sync.hasSynced) return;
    try {
      if (!await _sync.hasPermission()) return;
      await _runSync(askPermission: false, quiet: true);
    } catch (_) {
      // Quiet: the user did not ask; the sync button shows errors.
    }
  }

  /// Reads new SMS, uploads them, then refreshes. Returns a message for the user.
  Future<String> syncSms() async {
    if (syncing) return 'A sync is already running.';
    try {
      return await _runSync(askPermission: true, quiet: false);
    } on SmsPermissionDenied catch (e) {
      return e.toString();
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Could not read your SMS. Please try again.';
    }
  }

  Future<String> _runSync({required bool askPermission, required bool quiet}) async {
    syncing = true;
    syncStatus = quiet ? null : 'Starting…';
    notifyListeners();
    try {
      final report = await _sync.sync(
        askPermission: askPermission,
        onProgress: quiet
            ? null
            : (s) {
                syncStatus = s;
                notifyListeners();
              },
      );
      if (report.created > 0 || !quiet) await load();
      if (quiet && report.created > 0) _notices.add(report.summary);
      return report.summary;
    } finally {
      syncing = false;
      syncStatus = null;
      notifyListeners();
    }
  }

  Future<void> _onIncoming(List<InboxSms> messages) async {
    try {
      final outcome = await _sync.uploadIncoming(messages);
      if (outcome.created == 0) return;
      await load();
      final latest = data?.recent.firstOrNull;
      _notices.add(
        latest == null
            ? 'New payment added from SMS.'
            : 'Saved ${latest.isDebit ? '' : '+'}${money(latest.amount)} · ${latest.displayName}',
      );
    } on ApiException {
      // Offline: the next catch-up reads this SMS from the inbox.
    }
  }
}
