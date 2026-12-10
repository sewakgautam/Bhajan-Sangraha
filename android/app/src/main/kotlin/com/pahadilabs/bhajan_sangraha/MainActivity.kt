package com.pahadilabs.bhajan_sangraha

import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import io.flutter.embedding.android.FlutterFragmentActivity

/**
 * FlutterFragmentActivity, not FlutterActivity, and only so that
 * [enableEdgeToEdge] can be called at all: it is an androidx.activity
 * extension on ComponentActivity, and plain FlutterActivity extends
 * android.app.Activity.
 *
 * targetSdk is 36, so Android 15 enforces edge-to-edge whether the app asks
 * for it or not. Flutter's engine does not call EdgeToEdge.enable() itself
 * (flutter/flutter#192921), which is what left Play Console reporting
 * "Edge-to-edge may not display for all users" — the window ended up
 * edge-to-edge by enforcement rather than by declaration, and on some OEM
 * builds that is not the same thing.
 *
 * Calling it here declares it. The Dart side then has to agree: see
 * SystemUiMode.edgeToEdge in main.dart, without which Flutter's own default
 * flags pull the app back above the navigation bar.
 */
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Before super, so the window is edge-to-edge for the very first
        // frame rather than resizing under the splash.
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
    }
}
