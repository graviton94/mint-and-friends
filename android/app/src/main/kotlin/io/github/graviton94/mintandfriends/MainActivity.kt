package io.github.graviton94.mintandfriends

import com.android.installreferrer.api.InstallReferrerClient
import com.google.android.play.core.appupdate.AppUpdateManager
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.EventChannel
import com.android.installreferrer.api.InstallReferrerStateListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val updateRequest = 7301
    private var updates: AppUpdateManager? = null
    private var updateSink: EventChannel.EventSink? = null
    private val installListener = InstallStateUpdatedListener { st ->
        updateSink?.success(
            mapOf(
                "status" to st.installStatus(),
                "bytes" to st.bytesDownloaded(),
                "total" to st.totalBytesToDownload(),
            ),
        )
    }

    // 화면 그리기를 창 안(TextureView)에서 (D-258): 기본 SurfaceView 는 창과 따로 놓이는 층이라,
    // 삼성 게임 최적화 등이 해상도를 바꿔 끼우면 창과 크기가 어긋나 확대 · 잘림(1087)이나
    // 왼쪽 위 75% 구석 그리기(1089)가 났다. 창 안에서 그리면 창과 같은 비율로 함께 늘고 준다.
    override fun getRenderMode(): RenderMode = RenderMode.texture

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        // 앱 안에서 볼륨 버튼은 언제나 미디어 볼륨 (소리가 안 나는 순간에도 벨소리 볼륨으로 바뀌지 않게)
        volumeControlStream = android.media.AudioManager.STREAM_MUSIC
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        configureUpdates(flutterEngine)
        // Play 출시 전 보고서 · Firebase Test Lab 기기인지 (지표에서 빼기, D-068)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mint/device")
            .setMethodCallHandler { call, result ->
                if (call.method == "testLab") {
                    val v = try {
                        android.provider.Settings.System.getString(contentResolver, "firebase.test.lab")
                    } catch (e: Exception) { null }
                    result.success(v == "true")
                } else {
                    result.notImplemented()
                }
            }
        // 알림 켜기 안내 · 리뷰 요청 (D-171)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mint/prompt")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "notifyState" -> {
                        val runtime = android.os.Build.VERSION.SDK_INT >= 33
                        val perm = "android.permission.POST_NOTIFICATIONS"
                        val granted = !runtime ||
                            checkSelfPermission(perm) == android.content.pm.PackageManager.PERMISSION_GRANTED
                        result.success(
                            mapOf(
                                "enabled" to (android.os.Build.VERSION.SDK_INT < 24 ||
                                    (getSystemService(android.content.Context.NOTIFICATION_SERVICE)
                                        as android.app.NotificationManager).areNotificationsEnabled()),
                                "granted" to granted,
                                "runtime" to runtime,
                                "rationale" to (runtime && shouldShowRequestPermissionRationale(perm)),
                            ),
                        )
                    }
                    "notifySettings" -> {
                        try {
                            val i = android.content.Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                            startActivity(i)
                        } catch (e: Exception) {
                            val i = android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                .setData(android.net.Uri.parse("package:$packageName"))
                            try { startActivity(i) } catch (_: Exception) {}
                        }
                        result.success(null)
                    }
                    "review" -> {
                        val m = com.google.android.play.core.review.ReviewManagerFactory.create(this)
                        m.requestReviewFlow().addOnCompleteListener { t ->
                            if (t.isSuccessful) {
                                m.launchReviewFlow(this, t.result).addOnCompleteListener { result.success(true) }
                            } else {
                                result.success(false)
                            }
                        }
                    }
                    "store" -> {
                        val market = android.content.Intent(
                            android.content.Intent.ACTION_VIEW,
                            android.net.Uri.parse("market://details?id=$packageName"),
                        )
                        try {
                            startActivity(market)
                        } catch (e: Exception) {
                            try {
                                startActivity(
                                    android.content.Intent(
                                        android.content.Intent.ACTION_VIEW,
                                        android.net.Uri.parse("https://play.google.com/store/apps/details?id=$packageName"),
                                    ),
                                )
                            } catch (_: Exception) {}
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mint/haptic")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    val ok = try {
                        buzz(
                            call.argument<String>("kind") ?: "tap",
                            (call.argument<Double>("strength") ?: 1.0).toFloat().coerceIn(0.1f, 1f),
                        )
                    } catch (e: Exception) { false }
                    result.success(ok)
                } else {
                    result.notImplemented()
                }
            }
        // 친구 사진관 사진을 갤러리에 남긴다 (1.3.0). 못 남기면 false → 앱이 공유창을 연다
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mint/gallery")
            .setMethodCallHandler { call, result ->
                val png = call.argument<ByteArray>("png")
                val name = call.argument<String>("name")
                if (call.method != "save" || png == null || name == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                Thread {
                    val ok = savePhoto(png, name)
                    runOnUiThread { result.success(ok) }
                }.start()
            }
        // Play 설치 추천인 (초대 링크의 친구 코드, D-045): 첫 실행 때 한 번 읽는다.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mint/referrer")
            .setMethodCallHandler { call, result ->
                if (call.method != "get") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                var answered = false
                fun reply(v: String?) {
                    if (answered) return
                    answered = true
                    result.success(v)
                }
                val client = InstallReferrerClient.newBuilder(this).build()
                try {
                    client.startConnection(object : InstallReferrerStateListener {
                        override fun onInstallReferrerSetupFinished(code: Int) {
                            val v = if (code == InstallReferrerClient.InstallReferrerResponse.OK) {
                                try { client.installReferrer.installReferrer } catch (e: Exception) { null }
                            } else null
                            try { client.endConnection() } catch (_: Exception) {}
                            reply(v)
                        }

                        override fun onInstallReferrerServiceDisconnected() {
                            reply(null)
                        }
                    })
                } catch (e: Exception) {
                    reply(null)
                }
            }
    }

    // Android 10 부터는 권한 없이 자기 사진을 넣을 수 있다. 그 아래는 저장 권한이 필요해 묻지 않고 false.
    // 어떤 이유로든 못 남기면 false 만 돌려준다 (오류 창 · 권한 창 없이 앱이 공유창을 연다)
    private fun savePhoto(png: ByteArray, name: String): Boolean {
        if (android.os.Build.VERSION.SDK_INT < 29) return false
        var uri: android.net.Uri? = null
        try {
            val images = android.provider.MediaStore.Images.Media.getContentUri(
                android.provider.MediaStore.VOLUME_EXTERNAL_PRIMARY,
            )
            val values = android.content.ContentValues()
            values.put(android.provider.MediaStore.MediaColumns.DISPLAY_NAME, name)
            values.put(android.provider.MediaStore.MediaColumns.MIME_TYPE, "image/png")
            values.put(
                android.provider.MediaStore.MediaColumns.RELATIVE_PATH,
                android.os.Environment.DIRECTORY_PICTURES + "/MintAndFriends",
            )
            values.put(android.provider.MediaStore.MediaColumns.IS_PENDING, 1)
            uri = contentResolver.insert(images, values)
            val out = uri?.let { contentResolver.openOutputStream(it) }
            if (uri != null && out != null) {
                out.use { it.write(png) }
                val done = android.content.ContentValues()
                done.put(android.provider.MediaStore.MediaColumns.IS_PENDING, 0)
                if (contentResolver.update(uri, done, null, null) > 0) return true
            }
        } catch (e: Throwable) {
            android.util.Log.w("mint", "photo not saved: $e")
        }
        // 쓰다 만 사진은 남기지 않는다
        try {
            if (uri != null) contentResolver.delete(uri, null, null)
        } catch (e: Throwable) {
            android.util.Log.w("mint", "photo not removed: $e")
        }
        return false
    }

    // ---- Play 인앱 업데이트 (D-049)
    private fun configureUpdates(engine: FlutterEngine) {
        val m = AppUpdateManagerFactory.create(this)
        updates = m
        EventChannel(engine.dartExecutor.binaryMessenger, "mint/update/progress")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink) {
                    updateSink = sink
                    m.registerListener(installListener)
                }

                override fun onCancel(args: Any?) {
                    m.unregisterListener(installListener)
                    updateSink = null
                }
            })
        MethodChannel(engine.dartExecutor.binaryMessenger, "mint/update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "check" -> m.appUpdateInfo
                        .addOnSuccessListener { info ->
                            result.success(
                                mapOf(
                                    "available" to (info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE),
                                    "inProgress" to (info.updateAvailability() == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS),
                                    "versionCode" to info.availableVersionCode(),
                                    "flexible" to info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE),
                                    "immediate" to info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE),
                                    "status" to info.installStatus(),
                                    "staleDays" to (info.clientVersionStalenessDays() ?: -1),
                                    "priority" to info.updatePriority(),
                                ),
                            )
                        }
                        .addOnFailureListener { e -> result.error("check", e.message, null) }
                    "start" -> {
                        val immediate = call.argument<Boolean>("immediate") ?: false
                        val type = if (immediate) AppUpdateType.IMMEDIATE else AppUpdateType.FLEXIBLE
                        m.appUpdateInfo
                            .addOnSuccessListener { info ->
                                try {
                                    val ok = m.startUpdateFlowForResult(
                                        info,
                                        this,
                                        AppUpdateOptions.newBuilder(type).build(),
                                        updateRequest,
                                    )
                                    result.success(ok)
                                } catch (e: Exception) {
                                    result.error("start", e.message, null)
                                }
                            }
                            .addOnFailureListener { e -> result.error("start", e.message, null) }
                    }
                    "complete" -> {
                        m.completeUpdate()
                        result.success(true)
                    }
                    // Play 가 새 버전을 늦게 알려 줄 때: 스토어의 앱 페이지를 연다
                    "openStore" -> {
                        try {
                            startActivity(
                                android.content.Intent(
                                    android.content.Intent.ACTION_VIEW,
                                    android.net.Uri.parse("market://details?id=$packageName"),
                                ).addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK),
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                startActivity(
                                    android.content.Intent(
                                        android.content.Intent.ACTION_VIEW,
                                        android.net.Uri.parse("https://play.google.com/store/apps/details?id=$packageName"),
                                    ),
                                )
                                result.success(true)
                            } catch (e2: Exception) {
                                result.error("openStore", e2.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == updateRequest) {
            // 사용자가 업데이트 창을 닫았으면 알려 준다 (RESULT_OK 가 아니면 취소)
            updateSink?.success(mapOf("status" to if (resultCode == RESULT_OK) -1 else -2, "bytes" to 0L, "total" to 0L))
        }
    }

    /**
     * 게임 진동 (D-389). 폰이 섬세한 진동을 알면 그것으로, 아니면 길이 · 세기로 비슷하게.
     * 게임 진동(USAGE_GAME · USAGE_MEDIA)으로 울려 '터치 진동' 설정과 상관없이 난다 (앱 설정에서 끈다).
     */
    @Suppress("DEPRECATION")
    private fun buzz(kind: String, s: Float): Boolean {
        val v = getSystemService(android.content.Context.VIBRATOR_SERVICE) as? android.os.Vibrator
        if (v == null || !v.hasVibrator()) return false
        val sdk = android.os.Build.VERSION.SDK_INT
        // (쉬는 ms, 세기) 를 차례로
        val beats: List<Pair<Int, Float>> = when (kind) {
            "tick" -> listOf(0 to 0.35f)
            "merge" -> listOf(0 to s, 55 to s * 0.45f)
            "big" -> listOf(0 to 1f, 70 to 0.7f)
            "double" -> listOf(0 to 1f, 110 to 1f, 70 to 0.5f)
            else -> listOf(0 to 0.6f)
        }
        if (sdk < 26) {
            v.vibrate(if (kind == "tick") 8L else if (kind == "big" || kind == "double") 35L else 18L)
            return true
        }
        val click = android.os.VibrationEffect.Composition.PRIMITIVE_CLICK
        val effect = if (sdk >= 30 && v.areAllPrimitivesSupported(click)) {
            val c = android.os.VibrationEffect.startComposition()
            for ((gap, amp) in beats) c.addPrimitive(click, amp.coerceIn(0.05f, 1f), gap)
            c.compose()
        } else if (v.hasAmplitudeControl()) {
            val t = ArrayList<Long>()
            val a = ArrayList<Int>()
            for ((gap, amp) in beats) {
                t.add(gap.toLong()); a.add(0)
                t.add(if (kind == "tick") 8L else (12 + 12 * amp).toLong()); a.add((60 + 195 * amp).toInt().coerceIn(1, 255))
            }
            android.os.VibrationEffect.createWaveform(t.toLongArray(), a.toIntArray(), -1)
        } else if (sdk >= 29) {
            android.os.VibrationEffect.createPredefined(
                when (kind) {
                    "tick" -> android.os.VibrationEffect.EFFECT_TICK
                    "big" -> android.os.VibrationEffect.EFFECT_HEAVY_CLICK
                    "double" -> android.os.VibrationEffect.EFFECT_DOUBLE_CLICK
                    else -> android.os.VibrationEffect.EFFECT_CLICK
                },
            )
        } else {
            android.os.VibrationEffect.createOneShot(
                if (kind == "tick") 8L else if (kind == "big" || kind == "double") 35L else 18L,
                android.os.VibrationEffect.DEFAULT_AMPLITUDE,
            )
        }
        if (sdk >= 33) {
            v.vibrate(effect, android.os.VibrationAttributes.createForUsage(android.os.VibrationAttributes.USAGE_MEDIA))
        } else {
            v.vibrate(
                effect,
                android.media.AudioAttributes.Builder()
                    .setUsage(android.media.AudioAttributes.USAGE_GAME)
                    .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
        }
        return true
    }

    override fun onResume() {
        super.onResume()
        // 필수(전체 화면) 업데이트가 진행 중이었다면 이어서 보여 준다 · 다 받은 업데이트는 알려 준다
        updates?.appUpdateInfo?.addOnSuccessListener { info ->
            if (info.updateAvailability() == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS &&
                info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE) &&
                info.installStatus() != InstallStatus.DOWNLOADED
            ) {
                try {
                    updates?.startUpdateFlowForResult(
                        info,
                        this,
                        AppUpdateOptions.newBuilder(AppUpdateType.IMMEDIATE).build(),
                        updateRequest,
                    )
                } catch (_: Exception) {}
            }
            if (info.installStatus() == InstallStatus.DOWNLOADED) {
                updateSink?.success(mapOf("status" to InstallStatus.DOWNLOADED, "bytes" to 0L, "total" to 0L))
            }
        }
    }
}
