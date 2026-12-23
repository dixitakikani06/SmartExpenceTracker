package com.mit.expense_tracker

import android.content.Context
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.TimeUnit
import kotlin.coroutines.resume

/**
 * Uploads bank SMS that arrived while the app was closed. It starts the app's Dart code
 * without a screen (entry point `smsBackgroundMain` in lib/background_main.dart), which
 * signs the request with the saved session exactly like the app does.
 * WorkManager waits for a network connection and retries if the upload fails.
 */
class SmsUploadWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {

    override suspend fun doWork(): Result {
        val messages = inputData.getString(KEY_MESSAGES) ?: return Result.success()
        return when (withTimeoutOrNull(TimeUnit.MINUTES.toMillis(3)) { runDart(messages) }) {
            "done", "skipped" -> Result.success()
            else -> if (runAttemptCount < MAX_ATTEMPTS) Result.retry() else Result.success()
        }
    }

    private suspend fun runDart(messages: String): String = withContext(Dispatchers.Main) {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)

        val engine = FlutterEngine(applicationContext)
        try {
            suspendCancellableCoroutine { done ->
                MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
                    when (call.method) {
                        "messages" -> result.success(messages)
                        "finished" -> {
                            result.success(null)
                            if (done.isActive) done.resume(call.arguments as? String ?: "done")
                        }
                        else -> result.notImplemented()
                    }
                }
                engine.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(
                        loader.findAppBundlePath(),
                        "package:expense_tracker/background_main.dart",
                        "smsBackgroundMain",
                    )
                )
            }
        } finally {
            engine.destroy()
        }
    }

    companion object {
        const val CHANNEL = "com.mit.expense_tracker/background"
        private const val KEY_MESSAGES = "messages"
        private const val MAX_ATTEMPTS = 6

        fun enqueue(context: Context, messages: List<ReceivedSms>) {
            val json = JSONArray(messages.map { JSONObject(it.toMap()) }).toString()
            val request = OneTimeWorkRequestBuilder<SmsUploadWorker>()
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
                .setInputData(workDataOf(KEY_MESSAGES to json))
                .build()
            WorkManager.getInstance(context).enqueue(request)
        }
    }
}
