# Explicit ProGuard/R8 keep rules for Madeena native Kotlin layer (#53)
# Manifest components (Activities, Services, Receivers, Widgets)
-keep class uz.sanalar.app.MainActivity { *; }
-keep class uz.sanalar.app.CrashApp { *; }
-keep class uz.sanalar.app.CrashActivity { *; }
-keep class uz.sanalar.app.LockScreenActivity { *; }
-keep class uz.sanalar.app.AssistService { *; }
-keep class uz.sanalar.app.KeepService { *; }
-keep class uz.sanalar.app.LockService { *; }
-keep class uz.sanalar.app.TimelineService { *; }
-keep class uz.sanalar.app.BootReceiver { *; }
-keep class uz.sanalar.app.FocusReceiver { *; }
-keep class uz.sanalar.app.NotifReceiver { *; }
-keep class uz.sanalar.app.TimelineWidget { *; }
-keep class uz.sanalar.app.TrackerWidget { *; }

# MethodChannel / Firebase / Storage bridge helpers
-keep class uz.sanalar.app.NativeApi { *; }
-keep class uz.sanalar.app.AppCheck { *; }
-keep class uz.sanalar.app.GAuth { *; }
-keep class uz.sanalar.app.Store { *; }
-keep class uz.sanalar.app.Logic { *; }

# Suppress optional Play/Flutter deferred component warnings
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**
