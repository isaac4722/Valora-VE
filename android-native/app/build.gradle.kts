import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("keystore/valorave-release.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(keystorePropertiesFile.inputStream())
}

android {
    namespace = "ve.valorave.app"
    compileSdk = 34
    ndkVersion = "" // sin NDK: port 100% Kotlin

    defaultConfig {
        applicationId = "ve.valorave.app"
        minSdk = 24
        targetSdk = 34
        // v1.20.0-beta+86 (visible 63 = build − 23): pulido de insets reales.
        versionCode = 86
        versionName = "1.20.0-beta+86"
        vectorDrawables { useSupportLibrary = true }
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = rootProject.file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Rama EXPERIMENTAL: sin minify (cero riesgo de ruptura por R8
            // con reflection/serialization), firmada con keystore del repo.
            isMinifyEnabled = false
            isShrinkResources = false
            signingConfig = if (keystorePropertiesFile.exists())
                signingConfigs.getByName("release")
            else signingConfigs.getByName("debug")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    compileOptions {
        // java.time en API 24-25 (desugaring, como el Flutter con notificaciones)
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    buildFeatures {
        compose = true
    }
    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
            excludes += "/META-INF/INDEX.LIST"
        }
    }
}

dependencies {
    // ── AndroidX base ─────────────────────────────────────────────────
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.activity:activity-compose:1.9.2")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.6")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.6")

    // ── Compose (BOM) ──────────────────────────────────────────────────
    val composeBom = platform("androidx.compose:compose-bom:2024.09.03")
    implementation(composeBom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-core")
    debugImplementation("androidx.compose.ui:ui-tooling")

    // ── Navegación ────────────────────────────────────────────────────
    implementation("androidx.navigation:navigation-compose:2.8.1")

    // ── Kotlinx ───────────────────────────────────────────────────────
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")

    // ── Red: HTTP + SSE + socket.io (Sala modo Servidor) ──────────────
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("com.squareup.okhttp3:okhttp-sse:4.12.0")
    implementation("io.socket:socket.io-client:2.1.2")

    // ── Escáner (códigos) y QR ─────────────────────────────────────────
    implementation("com.google.zxing:core:3.5.3")
    // CameraX para el visor del escáner
    implementation("androidx.camera:camera-core:1.3.4")
    implementation("androidx.camera:camera-camera2:1.3.4")
    implementation("androidx.camera:camera-lifecycle:1.3.4")
    implementation("androidx.camera:camera-view:1.3.4")

    // ── Trabajo en 2º plano (refresco horario + respaldo semanal) ─────
    implementation("androidx.work:work-runtime-ktx:2.9.1")

    // ── Persistencia de ajustes (plan: shared_preferences → DataStore) ─
    implementation("androidx.datastore:datastore-preferences:1.1.1")

    // ── Sala P2P «Cerca» (Nearby Connections / Play Services) ─────────
    implementation("com.google.android.gms:play-services-nearby:19.3.0")

    // Desugaring java.time (minSdk 24)
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.3")
}
