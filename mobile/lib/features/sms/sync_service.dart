import '../../core/settings_store.dart';
import 'sms_reader.dart';
import 'sms_uploader.dart';

class SyncReport {
  SyncReport({required this.read, required this.outcome});

  /// SMS read from the inbox since the last sync.
  final int read;
  final UploadOutcome outcome;

  int get uploaded => outcome.sent;
  int get created => outcome.created;

  String get summary {
    if (read == 0) return 'You are up to date.';
    if (uploaded == 0) return 'Checked $read new SMS — none were bank payments.';
    if (created == 0) return 'Checked $uploaded bank SMS — nothing new.';
    return '$created new payment${created == 1 ? '' : 's'} added.';
  }
}

/// Keeps the server in step with this phone's bank SMS.
///
/// The inbox is read once: [sync] only reads messages newer than the last one it
/// handled, and the server stores each message once. New SMS that arrive while
/// the app is open come through [uploadIncoming] right away.
class SyncService {
  SyncService(this._settings, this._progress, this._uploader, [SmsReader? reader]) : _reader = reader ?? SmsReader();

  final SettingsStore _settings;
  final SyncProgress _progress;
  final SmsUploader _uploader;
  final SmsReader _reader;

  /// True once the first full read of the inbox has finished.
  bool get hasSynced => _progress.lastRun != null;

  Stream<List<InboxSms>> get incoming => _reader.incoming;

  Future<bool> hasPermission() => _reader.hasPermission();

  Future<SyncReport> sync({void Function(String status)? onProgress, bool askPermission = true}) async {
    if (askPermission) {
      await _reader.ensurePermission();
    } else if (!await _reader.hasPermission()) {
      throw SmsPermissionDenied(permanently: false);
    }

    final since = _progress.lastSms ?? DateTime.now().subtract(Duration(days: _settings.lookbackDays));
    onProgress?.call('Reading SMS…');
    final inbox = await _reader.readSince(since);

    final candidates = SmsUploader.transactional(inbox);
    final outcome = await _uploader.upload(
      candidates,
      onProgress: (done, total) =>
          onProgress?.call('Saving ${done + 1}–${(done + SmsUploader.batchSize).clamp(0, total)} of $total…'),
      afterBatch: (last) => _progress.setLastSms(last.receivedAt),
    );

    // Everything read is now handled, including the non-bank SMS that were skipped.
    if (inbox.isNotEmpty) await _progress.setLastSms(inbox.last.receivedAt);
    await _progress.setLastRun(DateTime.now());

    return SyncReport(read: inbox.length, outcome: outcome);
  }

  /// Saves SMS that just arrived. Does not move the inbox position: the next [sync]
  /// may see them again, and the server skips them as already stored.
  /// Before the first [sync] it does nothing: that sync will read these messages anyway.
  Future<UploadOutcome> uploadIncoming(List<InboxSms> messages) async {
    if (!hasSynced) return const UploadOutcome();
    final candidates = SmsUploader.transactional(messages);
    if (candidates.isEmpty) return const UploadOutcome();
    final outcome = await _uploader.upload(candidates);
    await _progress.setLastRun(DateTime.now());
    return outcome;
  }
}
