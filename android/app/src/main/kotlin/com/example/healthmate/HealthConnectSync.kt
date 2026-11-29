package com.example.healthmate

import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.AggregateGroupByPeriodRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.Period
import java.time.format.DateTimeFormatter
import java.util.TimeZone

class HealthConnectSync(
    private val activity: MainActivity,
    private val storage: WellnessStorage,
) {
    companion object {
        private const val PROVIDER_PACKAGE = "com.google.android.apps.healthdata"
        val STEP_PERMISSIONS: Set<String> = setOf(
            HealthPermission.getReadPermission(StepsRecord::class),
        )
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPermissionResult: MethodChannel.Result? = null

    private fun sdkStatus(): Int = try {
        HealthConnectClient.getSdkStatus(activity, PROVIDER_PACKAGE)
    } catch (_: Throwable) {
        HealthConnectClient.SDK_UNAVAILABLE
    }

    private fun statusLabel(code: Int): String = when (code) {
        HealthConnectClient.SDK_AVAILABLE -> "available"
        HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "update_required"
        else -> "unavailable"
    }

    fun getStatus(result: MethodChannel.Result) {
        val code = sdkStatus()
        if (code != HealthConnectClient.SDK_AVAILABLE) {
            val payload = JSONObject()
                .put("status", statusLabel(code))
                .put("available", false)
                .put("granted", false)
            result.success(payload.toString())
            return
        }
        scope.launch {
            try {
                val client = HealthConnectClient.getOrCreate(activity)
                val granted = client.permissionController.getGrantedPermissions()
                val hasSteps = granted.containsAll(STEP_PERMISSIONS)
                val payload = JSONObject()
                    .put("status", "available")
                    .put("available", true)
                    .put("granted", hasSteps)
                mainHandler.post { result.success(payload.toString()) }
            } catch (e: Throwable) {
                mainHandler.post {
                    val payload = JSONObject()
                        .put("status", "unavailable")
                        .put("available", false)
                        .put("granted", false)
                    result.success(payload.toString())
                }
            }
        }
    }

    fun requestPermissions(result: MethodChannel.Result) {
        val code = sdkStatus()
        if (code != HealthConnectClient.SDK_AVAILABLE) {
            result.success(
                JSONObject()
                    .put("status", statusLabel(code))
                    .put("available", false)
                    .put("granted", false)
                    .toString(),
            )
            return
        }
        if (pendingPermissionResult != null) {
            result.error("busy", "Đang chờ xác nhận quyền Health Connect.", null)
            return
        }
        pendingPermissionResult = result
        try {
            activity.launchHealthConnectPermissions(STEP_PERMISSIONS)
        } catch (e: Throwable) {
            pendingPermissionResult = null
            result.error("health_connect_error", e.message, null)
        }
    }

    fun onPermissionsResult(granted: Set<String>) {
        val pending = pendingPermissionResult ?: return
        pendingPermissionResult = null
        val hasSteps = granted.containsAll(STEP_PERMISSIONS)
        val payload = JSONObject()
            .put("status", "available")
            .put("available", true)
            .put("granted", hasSteps)
        pending.success(payload.toString())
    }

    fun openSettings(result: MethodChannel.Result) {
        try {
            val code = sdkStatus()
            if (code == HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED) {
                val market = Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse("market://details?id=$PROVIDER_PACKAGE"),
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                try {
                    activity.startActivity(market)
                } catch (_: Throwable) {
                    activity.startActivity(
                        Intent(
                            Intent.ACTION_VIEW,
                            Uri.parse("https://play.google.com/store/apps/details?id=$PROVIDER_PACKAGE"),
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                }
            } else {
                val intent = Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                activity.startActivity(intent)
            }
            result.success(true)
        } catch (e: Throwable) {
            result.error("health_connect_settings", e.message, null)
        }
    }

    fun syncSteps(uid: String, result: MethodChannel.Result) {
        val code = sdkStatus()
        if (code != HealthConnectClient.SDK_AVAILABLE) {
            result.error(
                "health_connect_unavailable",
                "Thiết bị chưa sẵn sàng Health Connect (${statusLabel(code)}).",
                null,
            )
            return
        }
        scope.launch {
            try {
                if (storage.activeUid() != uid) {
                    mainHandler.post {
                        result.error("account_mismatch", "Tài khoản đã thay đổi.", null)
                    }
                    return@launch
                }
                val client = HealthConnectClient.getOrCreate(activity)
                val granted = client.permissionController.getGrantedPermissions()
                if (!granted.containsAll(STEP_PERMISSIONS)) {
                    mainHandler.post {
                        result.error(
                            "permission_required",
                            "Chưa cấp quyền đọc bước chân trên Health Connect.",
                            null,
                        )
                    }
                    return@launch
                }

                val today = LocalDate.now()
                val startDate = today.minusDays(29)
                val startTime = startDate.atStartOfDay()
                val endTime = LocalDateTime.now().plusMinutes(1)
                val response = client.aggregateGroupByPeriod(
                    AggregateGroupByPeriodRequest(
                        metrics = setOf(StepsRecord.COUNT_TOTAL),
                        timeRangeFilter = TimeRangeFilter.between(startTime, endTime),
                        timeRangeSlicer = Period.ofDays(1),
                    ),
                )

                val fmt = DateTimeFormatter.ISO_LOCAL_DATE
                val nowMs = System.currentTimeMillis()
                val tzOffset = TimeZone.getDefault().getOffset(nowMs) / 60000
                val state = storage.read(uid, "steps")
                val days = state.optJSONObject("days") ?: JSONObject()
                var syncedDays = 0
                var todaySteps = 0L
                val todayKey = today.format(fmt)

                for (bucket in response) {
                    val dayKey = bucket.startTime.toLocalDate().format(fmt)
                    val hcSteps = (bucket.result[StepsRecord.COUNT_TOTAL] ?: 0L)
                        .coerceIn(0L, 150000L)
                    if (hcSteps <= 0L) continue
                    val existing = days.optJSONObject(dayKey)
                    val prevSteps = existing?.optLong("steps", 0L) ?: 0L
                    val mergedSteps = maxOf(prevSteps, hcSteps)
                    val record = (existing ?: JSONObject().put("startedAt", nowMs))
                        .put("steps", mergedSteps)
                        .put("measuredAt", nowMs)
                        .put("timezoneOffsetMinutes", tzOffset)
                    if (hcSteps >= prevSteps) {
                        record.put("source", "health_connect")
                    }
                    days.put(dayKey, record)
                    syncedDays++
                    if (dayKey == todayKey) {
                        todaySteps = mergedSteps
                    }
                }

                if (todaySteps == 0L) {
                    todaySteps = days.optJSONObject(todayKey)?.optLong("steps", 0L) ?: 0L
                }

                val keep = days.keys().asSequence().toList().sortedDescending().take(31).toSet()
                days.keys().asSequence().toList().filter { it !in keep }.forEach { days.remove(it) }
                state.put("days", days)
                state.put("lastHealthConnectSyncAt", nowMs)
                if (storage.activeUid() == uid) {
                    storage.write(uid, "steps", state)
                }

                val payload = JSONObject()
                    .put("syncedDays", syncedDays)
                    .put("todaySteps", todaySteps)
                    .put("syncedAt", nowMs)
                mainHandler.post { result.success(payload.toString()) }
            } catch (e: Throwable) {
                mainHandler.post {
                    result.error(
                        "health_connect_sync_failed",
                        e.message ?: "Chưa thể đồng bộ bước chân từ Health Connect.",
                        null,
                    )
                }
            }
        }
    }
}
