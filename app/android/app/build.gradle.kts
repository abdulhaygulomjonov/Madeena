plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase config bo'lmasa ham build yiqilmaydi: push shunchaki "mavjud emas" bo'ladi.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

val relStore = System.getenv("RELEASE_KEYSTORE_PATH")?.takeIf { it.isNotBlank() }
val relStorePass = System.getenv("RELEASE_KEYSTORE_PASSWORD").orEmpty()
val relAlias = System.getenv("RELEASE_KEY_ALIAS").orEmpty()
val relKeyPass = System.getenv("RELEASE_KEY_PASSWORD").orEmpty()
val hasReleaseKey = relStore != null && relStorePass.isNotEmpty() &&
    relAlias.isNotEmpty() && relKeyPass.isNotEmpty()

android {
    namespace = "uz.sanalar.app"
    compileSdk = 36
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
        minSdk = 24
        targetSdk = 36
        versionCode = (System.getenv("GITHUB_RUN_NUMBER")?.toIntOrNull()) ?: flutter.versionCode
        versionName = flutter.versionName
    }

    // Haqiqiy release kaliti muhit o'zgaruvchilari orqali beriladi (CI secrets).
    // Berilmasa release build to'xtaydi. Faqat sinov uchun ALLOW_DEBUG_SIGNING=true.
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

// Release kalitsiz release yig'ilmasin (debug build ta'sirlanmaydi).
gradle.taskGraph.whenReady {
    val isRelease = allTasks.any {
        it.project == project && it.name.contains("Release") &&
            (it.name.startsWith("package") || it.name.startsWith("sign"))
    }
    if (isRelease && !hasReleaseKey && System.getenv("ALLOW_DEBUG_SIGNING") != "true") {
        throw GradleException("Release kaliti berilmagan. SECURITY.md ga qarang.")
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation(platform("com.google.firebase:firebase-bom:33.7.0"))
    implementation("com.google.firebase:firebase-messaging")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.biometric:biometric:1.1.0")
    implementation("androidx.work:work-runtime:2.9.1")
    implementation("com.google.android.gms:play-services-auth:21.2.0")
}
