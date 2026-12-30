package com.itsshriks.proteen

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.activity.result.ActivityResultLauncher
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.HydrationRecord
import androidx.health.connect.client.records.NutritionRecord
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.health.connect.client.units.Energy
import androidx.health.connect.client.units.Mass
import androidx.health.connect.client.units.Volume
import com.getcapacitor.JSArray
import com.getcapacitor.JSObject
import com.getcapacitor.Plugin
import com.getcapacitor.PluginCall
import com.getcapacitor.PluginMethod
import com.getcapacitor.annotation.CapacitorPlugin
import java.time.Instant
import java.time.ZoneId
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Saves the nutrition of meals that were eaten and water to Health Connect.
 * Reads water from other apps for the total and, if turned on in Settings, nutrition for suggestions and goals.
 */
@CapacitorPlugin(name = "ProTeenHealth")
class ProTeenHealthPlugin : Plugin() {

    private class Problem(message: String) : Exception(message)

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val asking = Mutex() // one permission screen at a time
    private lateinit var launcher: ActivityResultLauncher<Set<String>>
    private var answer: CompletableDeferred<Unit>? = null

    private val writeMeals = HealthPermission.getWritePermission(NutritionRecord::class)
    private val readMeals = HealthPermission.getReadPermission(NutritionRecord::class)
    private val writeWater = HealthPermission.getWritePermission(HydrationRecord::class)
    private val readWater = HealthPermission.getReadPermission(HydrationRecord::class)

    override fun load() {
        launcher = bridge.registerForActivityResult(PermissionController.createRequestPermissionResultContract()) {
            answer?.complete(Unit)
        }
    }

    override fun handleOnDestroy() {
        scope.cancel()
    }

    private val available get() = HealthConnectClient.getSdkStatus(context) == HealthConnectClient.SDK_AVAILABLE

    private fun client(): HealthConnectClient {
        if (!available) throw Problem("Install or update Health Connect from the Play Store first.")
        return HealthConnectClient.getOrCreate(context)
    }

    /** Asks for what's missing. With `once`, only the first time, so that it doesn't keep coming back. */
    private suspend fun allowed(client: HealthConnectClient, wanted: Set<String>, once: String? = null): Set<String> = asking.withLock {
        val granted = client.permissionController.getGrantedPermissions()
        if (granted.containsAll(wanted)) return@withLock granted
        val settings = context.getSharedPreferences("health", Context.MODE_PRIVATE)
        if (once != null) {
            if (settings.getBoolean(once, false)) return@withLock granted
            settings.edit().putBoolean(once, true).apply()
        }
        val waiting = CompletableDeferred<Unit>()
        answer = waiting
        launcher.launch(wanted)
        waiting.await()
        client.permissionController.getGrantedPermissions()
    }

    private fun run(call: PluginCall, work: suspend () -> JSObject?) {
        scope.launch {
            try {
                val result = work()
                if (result == null) call.resolve() else call.resolve(result)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                call.reject(e.message ?: "Health Connect didn't answer.")
            }
        }
    }

    private fun time(call: PluginCall) = Instant.ofEpochMilli(call.data.optLong("at"))

    private fun offset(time: Instant) = ZoneId.systemDefault().rules.getOffset(time)

    /** {id, title, at, eaten, nutrition}: saves a meal, or takes it out again */
    @PluginMethod
    fun logMeal(call: PluginCall) = run(call) {
        val id = call.getString("id") ?: throw Problem("Invalid meal")
        val client = client()
        if (writeMeals !in allowed(client, setOf(writeMeals))) {
            throw Problem("To save meals, open Health Connect > App permissions > ProTeen and allow nutrition.")
        }
        if (call.getBoolean("eaten", true) != true) {
            client.deleteRecords(NutritionRecord::class, emptyList(), listOf(id))
            return@run null
        }
        val nutrition = call.getObject("nutrition") ?: JSObject()
        fun value(key: String) = nutrition.optDouble(key).takeIf { it.isFinite() && it >= 0 }
        fun grams(key: String) = value(key)?.let { Mass.grams(it) }
        fun milligrams(key: String) = value(key)?.let { Mass.milligrams(it) }
        // A record has to end after it starts, and not in the future
        val end = minOf(time(call), Instant.now())
        val start = end.minusSeconds(60)
        client.insertRecords(listOf(NutritionRecord(
            startTime = start, startZoneOffset = offset(start), endTime = end, endZoneOffset = offset(end),
            metadata = Metadata.manualEntry(id, System.currentTimeMillis()),
            name = call.getString("title"),
            energy = value("kcal")?.let { Energy.kilocalories(it) },
            protein = grams("protein_g"),
            totalFat = grams("fat_g"),
            totalCarbohydrate = grams("carbs_g"),
            iron = milligrams("iron_mg"),
            dietaryFiber = grams("fiber_g"),
            saturatedFat = grams("satfat_g"),
            sugar = grams("sugar_g"),
            sodium = milligrams("sodium_mg"),
            calcium = milligrams("calcium_mg"),
            potassium = milligrams("potassium_mg"),
            magnesium = milligrams("magnesium_mg"),
            zinc = milligrams("zinc_mg"),
            vitaminC = milligrams("vitamin_c_mg"),
            vitaminB12 = value("vitamin_b12_ug")?.let { Mass.micrograms(it) }
        )))
        null
    }

    /** {id, ml, at} saves a drink, {id, remove: true} takes it out again */
    @PluginMethod
    fun logWater(call: PluginCall) = run(call) {
        val id = call.getString("id") ?: throw Problem("Invalid drink")
        val client = client()
        if (writeWater !in allowed(client, setOf(writeWater, readWater), once = "askedWater")) {
            throw Problem("Saved in ProTeen only. To add water to Health Connect, open it > App permissions > ProTeen.")
        }
        if (call.getBoolean("remove", false) == true) {
            client.deleteRecords(HydrationRecord::class, emptyList(), listOf(id))
            return@run null
        }
        val end = minOf(time(call), Instant.now())
        val start = end.minusSeconds(1)
        client.insertRecords(listOf(HydrationRecord(
            startTime = start, startZoneOffset = offset(start), endTime = end, endZoneOffset = offset(end),
            volume = Volume.milliliters(call.data.optDouble("ml", 0.0)),
            metadata = Metadata.manualEntry(id, System.currentTimeMillis())
        )))
        null
    }

    /** {from, to}: water that other apps saved. Answers {drinks: [{at, ml, source}]}. */
    @PluginMethod
    fun readWater(call: PluginCall) = run(call) {
        val drinks = JSArray()
        if (available) {
            val client = client()
            if (readWater in allowed(client, setOf(writeWater, readWater), once = "askedWater")) {
                val range = TimeRangeFilter.between(
                    Instant.ofEpochMilli(call.data.optLong("from")), Instant.ofEpochMilli(call.data.optLong("to")))
                for (record in client.readRecords(ReadRecordsRequest(HydrationRecord::class, range)).records) {
                    val app = record.metadata.dataOrigin.packageName
                    if (app == context.packageName) continue
                    drinks.put(JSObject()
                        .put("at", record.startTime.toEpochMilli())
                        .put("ml", Math.round(record.volume.inMilliliters))
                        .put("source", appName(app)))
                }
            }
        }
        JSObject().put("drinks", drinks)
    }

    /** {from, to, ask}: the six nutrients with a goal. Answers {entries: [{at, own, key, value}]}. */
    @PluginMethod
    fun readNutrition(call: PluginCall) = run(call) {
        val client = client()
        val granted = if (call.getBoolean("ask", false) == true) allowed(client, setOf(readMeals))
            else client.permissionController.getGrantedPermissions()
        if (readMeals !in granted) throw Problem("Open Health Connect > App permissions > ProTeen and allow reading nutrition.")
        val range = TimeRangeFilter.between(
            Instant.ofEpochMilli(call.data.optLong("from")), Instant.ofEpochMilli(call.data.optLong("to")))
        val entries = JSArray()
        for (record in client.readRecords(ReadRecordsRequest(NutritionRecord::class, range)).records) {
            val values = mapOf(
                "kcal" to record.energy?.inKilocalories,
                "protein_g" to record.protein?.inGrams,
                "fat_g" to record.totalFat?.inGrams,
                "carbs_g" to record.totalCarbohydrate?.inGrams,
                "iron_mg" to record.iron?.inMilligrams,
                "fiber_g" to record.dietaryFiber?.inGrams)
            for ((key, value) in values) {
                if (value == null) continue
                entries.put(JSObject()
                    .put("at", record.startTime.toEpochMilli())
                    .put("own", record.metadata.dataOrigin.packageName == context.packageName)
                    .put("key", key)
                    .put("value", value))
            }
        }
        JSObject().put("entries", entries)
    }

    private fun appName(id: String): String = try {
        val apps = context.packageManager
        apps.getApplicationLabel(apps.getApplicationInfo(id, 0)).toString()
    } catch (e: Exception) {
        "Another app"
    }

    /** Opens the data in Health Connect, or the Play Store if it isn't installed */
    @PluginMethod
    fun openNutrition(call: PluginCall) = run(call) {
        val intent = if (available) HealthConnectClient.getHealthConnectManageDataIntent(context)
            else Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=com.google.android.apps.healthdata"))
        activity.startActivity(intent)
        null
    }
}
