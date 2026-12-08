plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase starts from google-services.json. The file holds an API key, so it
// is git-ignored and every machine supplies its own copy
// (docs/architecture.md, One-time setup). The Google services plugin stops a
// build that has no such file, so it is applied only when the file is there.
// Without it the app still builds and runs, with Firebase not started: no
// sign-in and no typed or spoken answers, while the 1990 button, the
// emergency card, the tips and button-only assessments work (E1, E2, Q3).
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
} else {
    logger.warn(
        "Suwa Maga: no android/app/google-services.json, so this build has no Firebase. " +
            "docs/architecture.md, One-time setup, says how to get the file.",
    )
}

android {
    namespace = "lk.suwamaga.suwa_maga"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "lk.suwamaga.suwa_maga"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // The Firebase plugins, google_sign_in and record each ask for 24 at
        // the versions in pubspec.lock. Flutter's own minimum is 24 too, so
        // nothing is raised here.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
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
