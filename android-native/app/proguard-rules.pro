# Port experimental sin R8: reglas informativas.
-keep class io.socket.** { *; }
-dontwarn io.socket.**
-keep class kotlinx.serialization.** { *; }
