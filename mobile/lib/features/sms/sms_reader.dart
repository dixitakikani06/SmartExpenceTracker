import 'package:flutter/services.dart';

class InboxSms {
  InboxSms({this.id, required this.sender, required this.body, required this.receivedAt});

  /// Inbox row id; null for a message handed over the moment it arrived.
  final int? id;
  final String sender;
  final String body;
  final DateTime receivedAt;

  factory InboxSms.fromChannel(Map<dynamic, dynamic> m) => InboxSms(
        id: (m['id'] as num?)?.toInt(),
        sender: m['address'] as String,
        body: m['body'] as String,
        receivedAt: DateTime.fromMillisecondsSinceEpoch((m['date'] as num).toInt()),
      );

  static bool isComplete(Map<dynamic, dynamic> m) => m['body'] != null && m['address'] != null && m['date'] != null;
}

class SmsPermissionDenied implements Exception {
  SmsPermissionDenied({required this.permanently});
  final bool permanently;

  @override
  String toString() => permanently
      ? 'SMS permission is blocked. Allow it in Android Settings > Apps > Smart Expense > Permissions.'
      : 'SMS permission is needed to read bank messages.';
}

/// Reads the SMS inbox and hears new SMS, through the native code in MainActivity.kt.
class SmsReader {
  static const _channel = MethodChannel('com.mit.expense_tracker/sms');
  static const _events = EventChannel('com.mit.expense_tracker/sms_events');

  /// Shows Android's SMS permission prompt if needed.
  Future<void> ensurePermission() async {
    final status = await _channel.invokeMethod<String>('requestPermission');
    if (status != 'granted') {
      throw SmsPermissionDenied(permanently: status == 'permanentlyDenied');
    }
  }

  /// Whether reading and hearing SMS is allowed, without asking.
  Future<bool> hasPermission() async => await _channel.invokeMethod<bool>('hasPermission') ?? false;

  /// Inbox messages received after [since], oldest first, at most [limit].
  Future<List<InboxSms>> readSince(DateTime since, {int limit = 5000}) async {
    final raw = await _channel.invokeListMethod<Map<dynamic, dynamic>>('readInbox', {
      'sinceMillis': since.millisecondsSinceEpoch,
      'limit': limit,
    });
    return (raw ?? const []).where(InboxSms.isComplete).map(InboxSms.fromChannel).toList();
  }

  /// Bank SMS arriving while the app is on screen. (When it is not, SmsUploadWorker.kt
  /// uploads them in the background instead.)
  Stream<List<InboxSms>> get incoming => _events.receiveBroadcastStream().map(
        (event) => [
          for (final m in (event as List<dynamic>).cast<Map<dynamic, dynamic>>())
            if (InboxSms.isComplete(m)) InboxSms.fromChannel(m),
        ],
      );
}
