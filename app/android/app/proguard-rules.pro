# Native Kotlin qatlami manifest, vidjet va xizmatlar orqali chaqiriladi: nomlari saqlanadi.
-keep class uz.sanalar.app.** { *; }

# Flutter/Play kutubxonalarining ixtiyoriy (ishlatilmaydigan) bog'liqliklari.
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**

# Google Sign-In (play-services-auth) va WorkManager o'z qoidalarini o'zi olib keladi.
