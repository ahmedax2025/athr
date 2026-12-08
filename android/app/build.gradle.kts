plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.atharlayanqati.athr"
    compileSdk = 36
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.atharlayanqati.athr"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("athrRelease") {
            storeFile = file("F:/athr/athr-upload.p12")
            storeType = "pkcs12"
            storePassword = System.getenv("ATHR_STORE_PASSWORD")
            keyAlias = System.getenv("ATHR_KEY_ALIAS")
            keyPassword = System.getenv("ATHR_KEY_PASSWORD")
        }
    }

    buildTypes {
        release {
            signingConfig = if (!System.getenv("ATHR_STORE_PASSWORD").isNullOrBlank()) {
                signingConfigs.getByName("athrRelease")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

    // NDK 27.0.12077973 is installed locally; skip Flutter's dummy CMake trigger.
    externalNativeBuild {
        cmake {
            path = null
        }
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.work:work-runtime-ktx:2.10.0")
    implementation("androidx.media:media:1.7.0")
}

if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

flutter {
    source = "../.."
}
