import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Push notifications: wires app/google-services.json into the build.
    id("com.google.gms.google-services")
}

// Which environment is this build? (UAT = testing, PROD = live.)
// 1. A --dart-define THANAL_ENV=… wins (VS Code configs, env/*.json).
// 2. Otherwise the switch line in lib/core/config/environment.dart.
// 3. Otherwise UAT.
val thanalEnv: String = run {
    val raw: String = (project.findProperty("dart-defines") as String?) ?: ""
    val defines: List<String> = raw.split(",")
        .filter { s: String -> s.isNotBlank() }
        .map { s: String -> String(Base64.getDecoder().decode(s)) }
    val forced: String? = defines.firstOrNull { d: String -> d.startsWith("THANAL_ENV=") }
        ?.substringAfter("=")
    val switchFile = rootProject.file("../lib/core/config/environment.dart")
    val fromSwitch: String? = if (switchFile.exists())
        Regex("""currentEnv\s*=\s*AppEnv\.(\w+)""").find(switchFile.readText())?.groupValues?.get(1)
    else null
    (forced ?: fromSwitch ?: "uat").also { println("Thanal environment: ${it.uppercase()}") }
}

android {
    namespace = "com.hopefoundation.thanal"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Needed by flutter_local_notifications (notifications in the panel).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // UAT and PROD are two separate apps, so both can sit on one tablet.
        applicationId = if (thanalEnv == "prod") "com.hopefoundation.thanal" else "com.hopefoundation.thanal.uat"
        manifestPlaceholders["appName"] = if (thanalEnv == "prod") "Thanal" else "Thanal UAT"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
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

dependencies {
    // AppCompat launch theme, needed by fingerprint unlock (local_auth) on older Android.
    implementation("androidx.appcompat:appcompat:1.7.0")
    // Java 8+ date APIs on older Android, for flutter_local_notifications.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

