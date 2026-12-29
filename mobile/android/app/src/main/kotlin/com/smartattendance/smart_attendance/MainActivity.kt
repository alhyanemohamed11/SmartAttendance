package com.smartattendance.smart_attendance

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val speechRequest = 4812
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smartattendance/dictee")
            .setMethodCallHandler { call, result ->
                when {
                    call.method != "ecouter" -> result.notImplemented()
                    pending != null -> result.error("busy", "Écoute en cours", null)
                    else -> {
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "fr-FR")
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "fr-FR")
                            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
                            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
                            putExtra(RecognizerIntent.EXTRA_PROMPT, "Réponse de l’étudiant")
                        }
                        pending = result
                        try {
                            startActivityForResult(intent, speechRequest)
                        } catch (e: ActivityNotFoundException) {
                            pending = null
                            result.error("missing", "Dictée Android indisponible", null)
                        } catch (e: SecurityException) {
                            pending = null
                            result.error("permission", "Micro indisponible", null)
                        }
                    }
                }
            }
    }

    @Deprecated("Android activity result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != speechRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val callback = pending
        pending = null
        val words = if (resultCode == Activity.RESULT_OK) {
            val candidates = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS).orEmpty()
            candidates.firstOrNull { candidate ->
                val normalized = candidate.trim().lowercase()
                    .replace(Regex("[éèêë]"), "e")
                    .replace(Regex("[.!,…\\s]+$"), "")
                normalized in setOf("present", "presente", "presence", "absent", "absente", "absence")
            } ?: candidates.firstOrNull()
        } else null
        callback?.success(words)
    }
}
