plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Google Services plugin (version declared in settings.gradle.kts):
    // generates R.string.default_web_client_id etc. from
    // google-services.json so Google Sign-In works. It also activates
    // FirebaseInitProvider auto-init; Dart-side Firebase.initializeApp
    // treats the resulting duplicate-app as success (see main.dart).
    id("com.google.gms.google-services")
}

android {
    namespace = "com.fx.quiz"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.fx.quiz"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Fixed debug keystore committed in the repo (android/debug.keystore,
    // standard Android debug credentials). The release build signs with
    // the debug keys (see below), and CI runners are ephemeral, so a
    // per-run generated keystore would give every APK a different SHA-1
    // and Firebase Google Sign-In registration would never stick.
    // This keystore is the public debug key — never use it for a
    // production release signing config.
    signingConfigs {
        getByName("debug") {
            storeFile = file("../debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // Release lint is disabled: lintVitalAnalyzeRelease crashes on JDK 17
    // with NoSuchMethodError 'List.removeLast()' (Java 21 API) inside
    // webview_flutter_android's lint analysis. Lint is a static check only;
    // disabling it does not change the app. (Local VM has no JDK 21.)
    lint {
        checkReleaseBuilds = false
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
