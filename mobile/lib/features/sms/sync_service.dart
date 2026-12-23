import '../../core/api_client.dart';
import '../../core/settings_store.dart';
import 'sms_filter.dart';
import 'sms_reader.dart';

class SyncReport {
  SyncReport({
    required this.read,
    required this.uploaded,
    required this.created,
    required this.duplicates,
    required this.ignoredByServer,
  });

  /// SMS read from the inbox since the last sync.
  final int read;

  /// Of those, the bank / UPI messages sent to the server.
  final int uploaded;

  /// New transactions the server recorded.
  final int created;
  final int duplicates;
  final int ignoredByServer;

  String get summary {
    if (read == 0) return 'No new SMS since the last sync.';
    if (uploaded == 0) return 'Checked $read new SMS — none were bank transactions.';
    return '$created new transaction${created == 1 ? '' : 's'} from $uploaded bank SMS.';
  }
}

/// Reads new inbox SMS, keeps the bank ones, and uploads them in batches.
/// Progress is saved after every successful batch, so an interrupted sync resumes.
class SyncService {
  SyncService(this._settings, this._progress, this._api, [SmsReader? reader]) : _reader = reader ?? SmsReader();

  final SettingsStore _settings;
  final SyncProgress _progress;
  final ApiClient _api;
  final SmsReader _reader;

  static const _batchSize = 200;

  Future<SyncReport> sync({void Function(String status)? onProgress}) async {
    await _reader.ensurePermission();

    final since = _progress.lastSms ?? DateTime.now().subtract(Duration(days: _settings.lookbackDays));
    onProgress?.call('Reading SMS…');
    final inbox = await _reader.readSince(since);

    final candidates = inbox.where(SmsFilter.isLikelyTransaction).toList();
    var created = 0, duplicates = 0, ignored = 0, uploaded = 0;

    for (var i = 0; i < candidates.length; i += _batchSize) {
      final batch = candidates.sublist(i, (i + _batchSize).clamp(0, candidates.length));
      onProgress?.call('Uploading ${i + batch.length} of ${candidates.length}…');

      final result = await _api.uploadSms(
        _settings.deviceId,
        batch
            .map((m) => {
                  'sender': m.sender,
                  'body': m.body,
                  'receivedAt': m.receivedAt.toUtc().toIso8601String(),
                })
            .toList(),
      );

      created += result.created;
      duplicates += result.duplicateTransactions;
      ignored += result.notTransactional;
      uploaded += batch.length;
      await _progress.setLastSms(batch.last.receivedAt);
    }

    // Everything read is now handled, including the non-bank SMS that were skipped.
    if (inbox.isNotEmpty) {
      await _progress.setLastSms(inbox.last.receivedAt);
    }
    await _progress.setLastRun(DateTime.now());

    return SyncReport(
      read: inbox.length,
      uploaded: uploaded,
      created: created,
      duplicates: duplicates,
      ignoredByServer: ignored,
    );
  }
}
