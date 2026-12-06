package com.tubepilot.app

import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Edge-to-edge: app draws behind the status / navigation bars on every Android version
        // (Android 15+ does this by default). Insets are handled on the Flutter side
        // (SystemUiMode.edgeToEdge in main.dart + SafeArea / MediaQuery padding).
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
    }
}