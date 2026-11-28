// Where the phone is, and place names, for the CoreLocation stand-ins in Frej/AndroidSupport.swift.
//
// Skip copies this file into the Frej module's Gradle project (package frej.module); AndroidPlatform in
// AndroidSupport.swift calls these from its #if SKIP block. Both use the platform's own LocationManager and Geocoder,
// so the app doesn't depend on Google Play services.
package frej.module

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import skip.foundation.ProcessInfo
import skip.ui.UIApplication

/// Reports the phone's location while the app is in the foreground, asking for permission the first time.
object FrejLocation {
    private const val PERMISSION_REQUEST = 7301
    // Like LocationProvider on iOS with its 10 m distance filter, but a weather forecast doesn't change over a few
    // meters, so updates are coarser
    private const val MIN_INTERVAL_MS = 60_000L
    private const val MIN_DISTANCE_M = 100f

    private var onLocation: ((Double, Double) -> Unit)? = null
    private var listening = false
    private var paused = false

    private val listener = LocationListener { location -> deliver(location) }

    fun start(callback: (Double, Double) -> Unit) {
        onLocation = callback
        val activity = UIApplication.shared.androidActivity ?: return
        if (hasPermission(activity)) {
            listen(activity)
        } else {
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
                PERMISSION_REQUEST
            )
        }
    }

    /// Called by MainActivity when the user has answered the permission dialog
    fun onPermissionsResult(activity: Activity) {
        if (onLocation != null && hasPermission(activity)) {
            listen(activity)
        }
    }

    /// Called by MainActivity, so the location isn't tracked in the background
    fun pause(context: Context) {
        paused = true
        if (listening) {
            context.getSystemService(LocationManager::class.java)?.removeUpdates(listener)
            listening = false
        }
    }

    fun resume(context: Context) {
        paused = false
        if (onLocation != null && hasPermission(context)) {
            listen(context)
        }
    }

    private fun hasPermission(context: Context): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

    @Suppress("MissingPermission")
    private fun listen(context: Context) {
        if (listening || paused) return
        val manager = context.getSystemService(LocationManager::class.java) ?: return
        val providers = manager.getProviders(true)
        // Start from the freshest location any provider already has, so the weather shows up right away
        providers.mapNotNull { manager.getLastKnownLocation(it) }.maxByOrNull { it.time }?.let { deliver(it) }
        val provider = listOf("fused", LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER, LocationManager.PASSIVE_PROVIDER)
            .firstOrNull { it in providers } ?: return
        manager.requestLocationUpdates(provider, MIN_INTERVAL_MS, MIN_DISTANCE_M, listener, Looper.getMainLooper())
        listening = true
    }

    private fun deliver(location: Location) {
        onLocation?.invoke(location.latitude, location.longitude)
    }
}

/// Place names for coordinates and coordinates for place names. Answers on the main thread with a JSON array of
/// placemarks in the shape of CLPlacemark in AndroidSupport.swift, or an empty string if the lookup failed.
object FrejGeocoder {
    fun search(query: String, onResult: (String) -> Unit) {
        lookup(onResult) { it.getFromLocationName(query, 10) }
    }

    fun reverse(latitude: Double, longitude: Double, onResult: (String) -> Unit) {
        lookup(onResult) { it.getFromLocation(latitude, longitude, 1) }
    }

    @Suppress("DEPRECATION")
    private fun lookup(onResult: (String) -> Unit, find: (Geocoder) -> List<Address>?) {
        val context = ProcessInfo.processInfo.androidContext
        // The blocking lookups work on every Android version; they just must not run on the main thread
        Thread {
            val json = try {
                if (!Geocoder.isPresent()) "" else toJSON(find(Geocoder(context)) ?: emptyList())
            } catch (e: Exception) {
                Log.w("FrejGeocoder", "Geocoding failed", e)
                ""
            }
            Handler(Looper.getMainLooper()).post { onResult(json) }
        }.start()
    }

    /// Where Google's data has a postal town instead of a locality, as in Sweden and the UK, Address leaves the
    /// locality out, and the town is only in the formatted address: "Gustav Adolfs torg 2, 111 52 Stockholm, Sweden".
    /// It's the part before the country, without the postal code.
    private fun postalTown(address: Address): String? {
        val parts = address.getAddressLine(0)?.split(",")?.map { it.trim() }?.toMutableList() ?: return null
        if (parts.size > 1 && parts.last() == address.countryName) parts.removeAt(parts.size - 1)
        val town = parts.lastOrNull()?.replace(address.postalCode ?: "", "")?.trim()
        return if (town.isNullOrEmpty() || town.any { it.isDigit() }) null else town
    }

    private fun toJSON(addresses: List<Address>): String {
        val array = JSONArray()
        for (address in addresses) {
            if (!address.hasLatitude() || !address.hasLongitude()) continue
            array.put(JSONObject().apply {
                put("name", address.featureName)
                put("locality", address.locality ?: address.subAdminArea ?: postalTown(address))
                put("administrativeArea", address.adminArea)
                put("country", address.countryName)
                put("latitude", address.latitude)
                put("longitude", address.longitude)
            })
        }
        return array.toString()
    }
}
