plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma de release desde keystore.properties (generado en CI desde secrets,
// NUNCA versionado — .gitignore; el archivo real vive en android/app/ — ver
// keystore.properties.example, v41/CONF-10).
import java.util.Properties
import java.io.FileInputStream
// Kotlin 2.3 eliminó el DSL viejo kotlinOptions (ahora es error): se
// usa compilerOptions con JvmTarget tipado.
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("keystore.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "ve.valorave.app"
    compileSdk = flutter.compileSdkVersion

    // NDK que piden los plugins (integration_test: 28.2.13676358). El
    // default de Flutter (27.0.12077973) chocaba con un warning en cada
    // build — las NDK son backward compatibles: se usa la más alta.
    ndkVersion = "28.2.13676358"

    compileOptions {
        // flutter_local_notifications exige core library desugaring.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        // applicationId cerrado por el dueño (§4.2): ve.valorave.app
        applicationId = "ve.valorave.app"
        // minSdk (v22.0 · orden del dueño «el mínimo posible o los estables»):
        // se toma DIRECTO del framework — flutter.minSdkVersion es el mínimo
        // ESTABLE que el motor Flutter soporta (24 · Android 7.0 en 3.47.4).
        // Sin hardcodes que lo suban ni lo bajen: API 9 (Android 2.3, 2010)
        // es técnicamente imposible para Flutter y cualquier valor forzado
        // rompería el build o ocultaría el mínimo real del framework.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Firma con el keystore de secrets (CI); sin él, falla a debug local.
            signingConfig = if (keystorePropertiesFile.exists())
                signingConfigs.getByName("release")
            else
                signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

// Kotlin 2.3: el DSL kotlinOptions murió (error en compilación del
// script) — se declara el target del compilador aquí, tipado.
kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_11
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Canal dev v22.4: FileProvider vive en androidx.core. Llega
    // transitivo por el embedding de Flutter, pero el canal de
    // instalación lo declara EXPLÍCITO — el manifest del propio repo ya
    // referencia androidx.core.content.FileProvider y así la versión no
    // depende de la transividad de terceros.
    implementation("androidx.core:core:1.13.1")
}

flutter {
    source = "../.."
}
