import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// SA12: the Firebase config is downloaded from the Firebase console (not a secret, never edited by hand). Without one
// for this applicationId the app still builds; receipt scanning then reports itself unavailable and the user types manually.
val firebaseConfig = file("google-services.json")
if (firebaseConfig.exists() && firebaseConfig.readText().contains("\"app.qassemha.app\"")) {
    apply(plugin = "com.google.gms.google-services")
} else {
    logger.warn("No Firebase config for app.qassemha.app in google-services.json: receipt scanning is disabled.")
}

// Release signing: read from android/key.properties (git-ignored) or, for CI, from the QESMA_KEYSTORE_* environment
// variables. With neither present the release build is signed with the DEBUG key so `flutter run --release` still
// works locally; docs/mobile-release.md and tool/check_release_artifact.sh refuse such an artifact for upload.
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
fun signingValue(prop: String, env: String): String? = keyProps.getProperty(prop) ?: System.getenv(env)
val storePath = signingValue("storeFile", "QESMA_KEYSTORE_FILE")


android {
    namespace = "app.qassemha.app"
    compileSdk = 37 // flutter_local_notifications needs 37 (ADR-013); Flutter's default is 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true // flutter_local_notifications (ADR-013)
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.qassemha.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24 // Android 7.0; raise only if a plugin requires it (see mobile/README.md)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Host of the invite App Link https://<host>/join/<code> (one place; must equal the backend's
        // qesma.invites.link-base). Override with -PqesmaLinkHost=... or in gradle.properties.
        manifestPlaceholders["qesmaLinkHost"] = (project.findProperty("qesmaLinkHost") as String?) ?: "qassemha.app"
    }

    signingConfigs {
        if (storePath != null) {
            create("release") {
                storeFile = file(storePath)
                storePassword = signingValue("storePassword", "QESMA_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "QESMA_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "QESMA_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
