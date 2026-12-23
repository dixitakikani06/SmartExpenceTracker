import 'package:flutter/services.dart';

class InboxSms {
  InboxSms({required this.id, required this.sender, required this.body, required this.receivedAt});
  final int id;
  final String sender;
  final String body;
  final DateTime receivedAt;
}

class SmsPermissionDenied implements Exception {
  SmsPermissionDenied({required this.permanently});
  final bool permanently;

  @override
  String toString() => permanently
      ? 'SMS permission is blocked. Allow it in Android Settings > Apps > Expense Tracker > Permissions.'
      : 'SMS permission is needed to read bank messages.';
}

/// Reads the SMS inbox through the native channel in MainActivity.kt.
class SmsReader {
  static const _channel = MethodChannel('com.mit.expense_tracker/sms');

  /// Shows Android's SMS permission prompt if needed.
  Future<void> ensurePermission() async {
    final status = await _channel.invokeMethod<String>('requestPermission');
    if (status != 'granted') {
      throw SmsPermissionDenied(permanently: status == 'permanentlyDenied');
    }
  }

  /// Inbox messages received after [since], oldest first, at most [limit].
  Future<List<InboxSms>> readSince(DateTime since, {int limit = 5000}) async {
    final raw = await _channel.invokeListMethod<Map<dynamic, dynamic>>('readInbox', {
      'sinceMillis': since.millisecondsSinceEpoch,
      'limit': limit,
    });

    return (raw ?? const [])
        .where((m) => m['body'] != null && m['address'] != null)
        .map((m) => InboxSms(
              id: (m['id'] as num).toInt(),
              sender: m['address'] as String,
              body: m['body'] as String,
              receivedAt: DateTime.fromMillisecondsSinceEpoch((m['date'] as num).toInt()),
            ))
        .toList();
  }
}
