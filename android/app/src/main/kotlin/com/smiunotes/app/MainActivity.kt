package com.smiunotes.app

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Minimal FCM delivery bridge. Supabase remains the only identity/data service.
 * FCM enrollment starts after student sign-in and Android notification permission.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "smiunotes/push"
    private val notificationPermissionRequest = 5127
    private var pendingTokenResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private val notificationPromptKey = "notification_permission_requested"
    private val imagePickerRequest = 6134
    private var pendingImageResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smiunotes/media_picker")
            .setMethodCallHandler { call, result ->
                if (call.method != "chooseImage") {
                    result.notImplemented()
                } else if (pendingImageResult != null) {
                    result.error("BUSY", "Image picker is already open.", null)
                } else {
                    pendingImageResult = result
                    try {
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                            putExtra(Intent.EXTRA_MIME_TYPES,
                                arrayOf("image/jpeg", "image/png", "image/webp"))
                        }, imagePickerRequest)
                    } catch (_: Exception) {
                        pendingImageResult = null
                        result.error("PICKER_UNAVAILABLE", "Cannot open image picker.", null)
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smiunotes/external_links")
            .setMethodCallHandler { call, result ->
                if (call.method != "openUrl") {
                    result.notImplemented()
                } else {
                    val raw = call.argument<String>("url")
                    val url = raw?.let { Uri.parse(it) }
                    if (url == null || url.scheme != "https" || url.host.isNullOrEmpty() ||
                        !url.userInfo.isNullOrEmpty()) {
                        result.error("INVALID_URL", "HTTPS URL required.", null)
                    } else {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, url).apply {
                                addCategory(Intent.CATEGORY_BROWSABLE)
                            })
                            result.success(null)
                        } catch (_: Exception) {
                            result.error("NO_BROWSER", "No app available for link.", null)
                        }
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "notificationsAllowed" -> result.success(notificationsAllowed())
                    "setGuestAnnouncements" -> {
                        val enabled = call.argument<Boolean>("enabled") == true
                        if (!notificationsAllowed()) {
                            result.success(null)
                        } else {
                            val messaging = FirebaseMessaging.getInstance()
                            val preferences = getSharedPreferences(SmiuNotesMessagingService.PREFS, MODE_PRIVATE)
                            val canSubscribe = !preferences.getBoolean(SmiuNotesMessagingService.OPTED_IN, false) &&
                                !preferences.getBoolean(SmiuNotesMessagingService.GUEST_BLOCKED, false)
                            if (enabled && !canSubscribe) {
                                result.success(null)
                            } else {
                                SmiuNotesMessagingService.createChannel(this)
                                val task = if (enabled)
                                    messaging.subscribeToTopic(SmiuNotesMessagingService.PUBLIC_TOPIC)
                                else messaging.unsubscribeFromTopic(SmiuNotesMessagingService.PUBLIC_TOPIC)
                                task.addOnCompleteListener {
                                    if (it.isSuccessful) result.success(null)
                                    else result.error("FCM_UNAVAILABLE", "Announcement subscription unavailable.", null)
                                }
                            }
                        }
                    }
                    "openNotificationSettings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= 26) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                .setData(Uri.fromParts("package", packageName, null))
                        }
                        startActivity(intent)
                        result.success(null)
                    }
                    "requestPermission" -> {
                        if (notificationsAllowed() || !canPromptForNotifications(automatic = true)) {
                            result.success(notificationsAllowed())
                        } else if (pendingTokenResult != null || pendingPermissionResult != null) {
                            result.success(false)
                        } else {
                            pendingPermissionResult = result
                            showNotificationPermissionPrompt()
                        }
                    }
                    "requestToken" -> {
                        if (call.argument<Boolean>("consent") != true) {
                            result.error("CONSENT_REQUIRED", "User opt-in required.", null)
                        } else if (pendingTokenResult != null) {
                            result.error("BUSY", "Permission request already in progress.", null)
                        } else if (pendingPermissionResult != null) {
                            pendingTokenResult = result
                        } else if (notificationsAllowed()) {
                            obtainToken(result)
                        } else if (canPromptForNotifications(call.argument<Boolean>("automatic") == true)) {
                            pendingTokenResult = result
                            showNotificationPermissionPrompt()
                        } else {
                            result.error("PERMISSION_DENIED", "Notifications are disabled.", null)
                        }
                    }
                    "disablePush" -> {
                        getSharedPreferences(SmiuNotesMessagingService.PREFS, MODE_PRIVATE)
                            .edit().putBoolean(SmiuNotesMessagingService.GUEST_BLOCKED, true)
                            .putBoolean(SmiuNotesMessagingService.OPTED_IN, false).apply()
                        FirebaseMessaging.getInstance().isAutoInitEnabled = false
                        FirebaseMessaging.getInstance().deleteToken()
                            .addOnCompleteListener { task ->
                                if (task.isSuccessful) {
                                    getSharedPreferences(SmiuNotesMessagingService.PREFS, MODE_PRIVATE)
                                        .edit().remove(SmiuNotesMessagingService.GUEST_BLOCKED).apply()
                                    result.success(null)
                                } else result.error("TOKEN_REMOVE_FAILED", "Unable to remove device token.", null)
                            }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Android framework callback used for the document picker")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != imagePickerRequest) return
        val callback = pendingImageResult ?: return
        pendingImageResult = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            callback.success(null)
            return
        }
        try {
            val uri = data.data!!
            val bytes = contentResolver.openInputStream(uri)?.use { stream ->
                val output = java.io.ByteArrayOutputStream()
                val buffer = ByteArray(8192)
                while (true) {
                    val count = stream.read(buffer)
                    if (count < 0) break
                    if (output.size() + count > 2_500_000) {
                        throw IllegalArgumentException("Image too large.")
                    }
                    output.write(buffer, 0, count)
                }
                output.toByteArray()
            }
            if (bytes == null || bytes.size < 2000) {
                callback.error("INVALID_IMAGE", "Choose a valid image.", null)
            } else {
                // Flutter StandardMessageCodec maps ByteArray to Uint8List.
                callback.success(bytes)
            }
        } catch (_: Exception) {
            callback.error("INVALID_IMAGE", "Image must be 2 KB-2.5 MB.", null)
        }
    }

    private fun notificationsAllowed(): Boolean =
        NotificationManagerCompat.from(this).areNotificationsEnabled()

    private fun canPromptForNotifications(automatic: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            return false
        }
        val asked = getSharedPreferences(SmiuNotesMessagingService.PREFS, MODE_PRIVATE)
            .getBoolean(notificationPromptKey, false)
        return !asked || (!automatic &&
            shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS))
    }

    private fun showNotificationPermissionPrompt() {
        getSharedPreferences(SmiuNotesMessagingService.PREFS, MODE_PRIVATE)
            .edit().putBoolean(notificationPromptKey, true).apply()
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            notificationPermissionRequest
        )
    }

    private fun obtainToken(result: MethodChannel.Result) {
        SmiuNotesMessagingService.createChannel(this)
        val messaging = FirebaseMessaging.getInstance()
        messaging.isAutoInitEnabled = true
        messaging.unsubscribeFromTopic(SmiuNotesMessagingService.PUBLIC_TOPIC).continueWithTask {
            if (!it.isSuccessful) throw it.exception ?: IllegalStateException("Unsubscribe failed")
            messaging.token
        }.addOnCompleteListener { task ->
            if (!task.isSuccessful || task.result.isNullOrBlank()) {
                result.error("FCM_UNAVAILABLE", "Push token unavailable.", null)
            } else {
                getSharedPreferences(SmiuNotesMessagingService.PREFS, MODE_PRIVATE)
                    .edit().putBoolean(SmiuNotesMessagingService.OPTED_IN, true).apply()
                result.success(task.result)
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != notificationPermissionRequest) return
        val allowed = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED &&
            notificationsAllowed()
        val permissionResult = pendingPermissionResult
        pendingPermissionResult = null
        permissionResult?.success(allowed)
        val tokenResult = pendingTokenResult
        pendingTokenResult = null
        if (tokenResult != null) {
            if (allowed) obtainToken(tokenResult)
            else tokenResult.error("PERMISSION_DENIED", "Notifications are disabled.", null)
        }
    }
}
