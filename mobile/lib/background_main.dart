import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api_client.dart';
import 'core/http_transport.dart';
import 'core/session/authorized_client.dart';
import 'core/session/session_manager.dart';
import 'core/session/session_store.dart';
import 'core/settings_store.dart';
import 'features/sms/sms_reader.dart';
import 'features/sms/sms_uploader.dart';
import 'features/sms/sync_service.dart';

const _channel = MethodChannel('com.mit.expense_tracker/background');

/// Runs without a screen when a bank SMS arrives while the app is closed
/// (started by SmsUploadWorker.kt). Saves the SMS with the signed-in user's
/// session, then tells the worker how it went: "done", "skipped" or "retry".
@pragma('vm:entry-point')
Future<void> smsBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  String outcome;
  try {
    final raw = jsonDecode(await _channel.invokeMethod<String>('messages') ?? '[]') as List<dynamic>;
    final messages = [
      for (final m in raw.cast<Map<String, dynamic>>())
        if (InboxSms.isComplete(m)) InboxSms.fromChannel(m),
    ];
    outcome = await uploadInBackground(messages);
  } catch (_) {
    outcome = 'retry';
  }
  await _channel.invokeMethod<void>('finished', outcome);
}

/// Separate from the entry point so tests can call it.
Future<String> uploadInBackground(List<InboxSms> messages, {HttpTransport? transport}) async {
  final settings = SettingsStore(await SharedPreferences.getInstance());
  await settings.load();

  final http = transport ?? HttpTransport();
  final store = SessionStore();
  final session = SessionManager(http, store);
  final user = await store.readUser();
  if (user == null || !await session.restore()) return 'skipped'; // signed out

  final api = ApiClient(AuthorizedClient(http, session));
  final sync = SyncService(settings, settings.syncProgressFor(user.id), SmsUploader(api, settings.deviceId));
  if (!sync.hasSynced) return 'skipped'; // the first sync will read the inbox anyway

  try {
    await sync.uploadIncoming(messages);
    return 'done';
  } on ApiException catch (e) {
    // Signed out or the session ended: nothing to retry until the user signs in again.
    if (e.isSessionOver || (e.statusCode ?? 500) < 500) return 'skipped';
    return 'retry';
  }
}
