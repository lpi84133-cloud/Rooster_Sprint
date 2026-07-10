import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // Flutter's built-in Kotlin support is used — do NOT add id("kotlin-android") here.
    // See https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.roostsprint.roostersprint"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Match Kotlin 2.2.20's default JVM target so the KGP + JavaC tasks
        // stay in sync (the plugin no longer accepts a lower JVM target
        // than the Kotlin toolchain).
        sourceCompatibility = JavaVersion.VERSION_21
        targetCompatibility = JavaVersion.VERSION_21
        // Required by flutter_local_notifications 19.x (java.time via
        // ThreeTenABP → desugared java.time on API < 26 devices).
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.roostsprint.roostersprint"
        // Android 8.0 (Oreo) — lowest OS level supported.  AppsFlyer 6.17+
        // and Firebase 4.x officially target 24+; pinning to 26 gives us
        // stable Play Integrity + FCM behaviour without 5.x-era shims.
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            isShrinkResources = false
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

    packaging {
        resources {
            excludes += setOf(
                "META-INF/AL2.0",
                "META-INF/LGPL2.1",
                "META-INF/DEPENDENCIES"
            )
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
