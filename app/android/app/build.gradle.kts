plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "uz.sanalar.app"
    compileSdk = 35
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "uz.madeena.app"
        // SINOV: eski ilova ustiga o'rnatilmasligi uchun alohida paket.
        applicationIdSuffix = ".test"
        minSdk = 23
        targetSdk = 35
        versionCode = (System.getenv("GITHUB_RUN_NUMBER")?.toIntOrNull()) ?: flutter.versionCode
        versionName = flutter.versionName
    }

    // Haqiqiy release kaliti muhit o'zgaruvchilari orqali beriladi (CI secrets).
    // Berilmasa, avvalgi xatti-harakat saqlanadi: debug.keystore (in-place yangilanish va
    // Google OAuth SHA-1 uchun). Play Store ga chiqarishdan oldin albatta o'z kalitingizni bering.
    val relStore = System.getenv("RELEASE_KEYSTORE_PATH")?.takeIf { it.isNotBlank() }
    val relStorePass = System.getenv("RELEASE_KEYSTORE_PASSWORD").orEmpty()
    val relAlias = System.getenv("RELEASE_KEY_ALIAS").orEmpty()
    val relKeyPass = System.getenv("RELEASE_KEY_PASSWORD").orEmpty()
    val hasReleaseKey = relStore != null && relStorePass.isNotEmpty() &&
        relAlias.isNotEmpty() && relKeyPass.isNotEmpty()

    signingConfigs {
        create("release") {
            if (hasReleaseKey) {
                storeFile = file(relStore!!)
                storePassword = relStorePass
                keyAlias = relAlias
                keyPassword = relKeyPass
            } else {
                storeFile = file("debug.keystore")
                storePassword = "android"
                keyAlias = "androiddebugkey"
                keyPassword = "android"
            }
        }
        getByName("debug") {
            storeFile = file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
        debug {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.biometric:biometric:1.1.0")
    implementation("androidx.work:work-runtime:2.12.0")
    implementation("com.google.android.gms:play-services-auth:21.2.0")
}
