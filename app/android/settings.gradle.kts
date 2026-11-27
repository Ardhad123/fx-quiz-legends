pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
    // Google Services plugin: processes google-services.json into Android
    // resources (google_app_id, default_web_client_id, ...). Required so
    // Google Sign-In can find the web client ID (oauth_client type 3)
    // at runtime — without it, sign-in fails with
    // MISSING_SERVER_CLIENT_ID. 4.4.4 is the current version for AGP 9.x.
    id("com.google.gms.google-services") version "4.4.4" apply false
}

include(":app")
