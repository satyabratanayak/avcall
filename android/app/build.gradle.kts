plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace  = "com.hipster.avcall"
    compileSdk = 36  // SDK 36 required by app_links, path_provider_android, shared_preferences_android
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.hipster.avcall"
        minSdk = 24  // Amazon Chime SDK minimum (Android 7.0)
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    packagingOptions {
        // Required by Chime SDK — two native libs ship multiple ABIs;
        // the packager must pick one rather than failing on duplication.
        pickFirst("**/libc++_shared.so")
        pickFirst("**/libchrome_zlib.so")
    }

    signingConfigs {
        // Release signing reads from environment variables so the keystore
        // never touches source control.  Set these before a Play Store build:
        //   ANDROID_KEYSTORE_PATH   — absolute path to your .jks / .keystore file
        //   ANDROID_KEY_ALIAS       — key alias inside the keystore
        //   ANDROID_STORE_PASSWORD  — keystore password
        //   ANDROID_KEY_PASSWORD    — key password
        //
        // Falls back to the debug keystore for local `flutter run --release` convenience.
        create("release") {
            storeFile   = System.getenv("ANDROID_KEYSTORE_PATH")
                ?.let { file(it) }
                ?: signingConfigs.getByName("debug").storeFile
            storePassword = System.getenv("ANDROID_STORE_PASSWORD")
                ?: signingConfigs.getByName("debug").storePassword
            keyAlias      = System.getenv("ANDROID_KEY_ALIAS")
                ?: signingConfigs.getByName("debug").keyAlias
            keyPassword   = System.getenv("ANDROID_KEY_PASSWORD")
                ?: signingConfigs.getByName("debug").keyPassword
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Amazon Chime SDK dependencies are declared in plugins/aws_chime/android/build.gradle
    // and pulled in transitively. Only packagingOptions (above) need to stay here
    // because they affect final APK assembly, which is an app-level concern.
}
