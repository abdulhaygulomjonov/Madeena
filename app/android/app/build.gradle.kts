plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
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
            enableV1Signing = true
            enableV2Signing = true
            enableV3Signing = true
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
        create("staging") {
            initWith(getByName("release"))
            signingConfig = signingConfigs.getByName("debug")
            matchingFallbacks += listOf("release")
        }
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
    // CI'da push (avtomatik reliz) debug kalit bilan hech qachon chiqmaydi.
    val debugAllowed = System.getenv("ALLOW_DEBUG_SIGNING") == "true" &&
        System.getenv("GITHUB_EVENT_NAME") != "push"
    if (isRelease && !hasReleaseKey && !debugAllowed) {
        throw GradleException("Release kaliti berilmagan. SECURITY.md ga qarang.")
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.biometric:biometric:1.1.0")
    implementation("com.google.android.gms:play-services-auth:21.2.0")
    implementation(platform("com.google.firebase:firebase-bom:34.9.0"))
    implementation("com.google.firebase:firebase-appcheck-playintegrity")
    testImplementation("junit:junit:4.13.2")
}
