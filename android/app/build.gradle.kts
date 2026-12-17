plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeystorePath = System.getenv("ANDROID_KEYSTORE_PATH")

android {
    namespace = "com.example.origin_club"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.origin_club"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (!releaseKeystorePath.isNullOrBlank()) {
        signingConfigs.create("release") {
            storeFile = file(releaseKeystorePath)
            storePassword = checkNotNull(System.getenv("ANDROID_KEYSTORE_PASSWORD"))
            keyAlias = checkNotNull(System.getenv("ANDROID_KEY_ALIAS"))
            keyPassword = checkNotNull(System.getenv("ANDROID_KEY_PASSWORD"))
        }
    }

    buildTypes {
        release {
            proguardFiles("proguard-rules.pro")
            // A debug key is sufficient for installable test APKs.
            signingConfig = signingConfigs.getByName(
                if (releaseKeystorePath.isNullOrBlank()) "debug" else "release"
            )
        }
    }
}

flutter {
    source = "../.."
}
