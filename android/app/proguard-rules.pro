# ── MOBI ProGuard / R8 Keep Rules ──────────────────────────────────

# ── Flutter ──
# Allow R8 to remove the Play Store deferred-component implementation.
# Mobio packages its Flutter assets in the base app.
-keep class !io.flutter.embedding.android.FlutterPlayStoreSplitApplication,
            !io.flutter.embedding.engine.deferredcomponents.PlayStoreDeferredComponentManager*,
            io.flutter.** { *; }

-keepattributes Signature
-keepattributes *Annotation*

# ── General ──
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
