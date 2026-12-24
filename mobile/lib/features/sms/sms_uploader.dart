import '../../core/api_client.dart';
import '../../core/models.dart';
import 'sms_filter.dart';
import 'sms_reader.dart';

/// Totals of one or more uploads.
class UploadOutcome {
  const UploadOutcome({this.sent = 0, this.created = 0, this.duplicates = 0, this.ignored = 0});
  final int sent;
  final int created;
  final int duplicates;
  final int ignored;

  UploadOutcome operator +(SmsBatchResult r) => UploadOutcome(
        sent: sent + r.received,
        created: created + r.created,
        duplicates: duplicates + r.duplicateTransactions,
        ignored: ignored + r.notTransactional,
      );
}

/// Sends bank SMS to the server, which stores each one once and turns it into a transaction.
/// Used by the full inbox sync, by live SMS while the app is open, and by the background job.
class SmsUploader {
  SmsUploader(this._api, this._deviceId);

  final ApiClient _api;
  final String _deviceId;

  static const batchSize = 200;

  /// Keeps only likely bank / UPI messages; personal SMS and OTPs never leave the phone.
  static List<InboxSms> transactional(Iterable<InboxSms> messages) =>
      messages.where(SmsFilter.isLikelyTransaction).toList();

  /// Uploads [messages] (already filtered) in batches. [afterBatch] runs after each
  /// successful batch, so a sync that is cut off can resume from there.
  Future<UploadOutcome> upload(
    List<InboxSms> messages, {
    Future<void> Function(InboxSms lastInBatch)? afterBatch,
    void Function(int done, int total)? onProgress,
  }) async {
    var outcome = const UploadOutcome();
    for (var i = 0; i < messages.length; i += batchSize) {
      final batch = messages.sublist(i, (i + batchSize).clamp(0, messages.length));
      onProgress?.call(i, messages.length);
      final result = await _api.uploadSms(_deviceId, [
        for (final m in batch)
          {'sender': m.sender, 'body': m.body, 'receivedAt': m.receivedAt.toUtc().toIso8601String()},
      ]);
      outcome = outcome + result;
      await afterBatch?.call(batch.last);
    }
    return outcome;
  }
}
