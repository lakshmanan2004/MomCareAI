import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// DEF-001: Load release signing credentials from ignored android/key.properties.
// Never fall back to debug signing for release builds.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasKeystoreProperties = keystorePropertiesFile.exists()
if (hasKeystoreProperties) {
    FileInputStream(keystorePropertiesFile).use { stream ->
        keystoreProperties.load(stream)
    }
}

val requiredSigningKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val isReleaseBuildRequested = gradle.startParameter.taskNames.any { task ->
    task.contains("release", ignoreCase = true)
}

if (isReleaseBuildRequested) {
    if (!hasKeystoreProperties) {
        throw GradleException(
            "DEF-001 guard: Missing android/key.properties for release signing. " +
                "Copy android/key.properties.example to android/key.properties and configure your upload keystore."
        )
    }
    val missingKeys = requiredSigningKeys.filter { key ->
        keystoreProperties.getProperty(key)?.trim().isNullOrEmpty()
    }
    if (missingKeys.isNotEmpty()) {
        throw GradleException(
            "DEF-001 guard: Incomplete android/key.properties. Missing: ${missingKeys.joinToString(", ")}"
        )
    }
    val configuredStoreFile = rootProject.file(keystoreProperties.getProperty("storeFile")!!.trim())
    if (!configuredStoreFile.exists()) {
        throw GradleException(
            "DEF-001 guard: Release keystore file not found at ${configuredStoreFile.path}."
        )
    }
}

// DEF-002: Production reverse-domain Android application ID.
// Override temporarily with -PAPP_ID=<id> only when testing against legacy Firebase config.
val resolvedApplicationId = (project.findProperty("APP_ID") as String?)
    ?.trim()
    ?.takeIf { it.isNotEmpty() }
    ?: "com.momcareai.app"

android {
    namespace = "com.momcareai.app"
    // flutter_local_notifications 23 requires Android API 37 at compile time;
    // runtime support remains governed by minSdk/targetSdk below.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = resolvedApplicationId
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

    signingConfigs {
        if (hasKeystoreProperties &&
            requiredSigningKeys.all { !keystoreProperties.getProperty(it)?.trim().isNullOrEmpty() }
        ) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")!!.trim()
                keyPassword = keystoreProperties.getProperty("keyPassword")!!.trim()
                storeFile = rootProject.file(keystoreProperties.getProperty("storeFile")!!.trim())
                storePassword = keystoreProperties.getProperty("storePassword")!!.trim()
            }
        }
    }

    buildTypes {
        debug {
            if (System.getenv("MOMCARE_ISOLATED_QA") == "1") {
                applicationIdSuffix = ".phase2qa"
            }
        }
        release {
            signingConfig = signingConfigs.findByName("release")
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
