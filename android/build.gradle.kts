allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// v47 (reparación Build · run 48934769340): el módulo integration_test del
// SDK pide androidx.test con versiones DINÁMICAS (runner/rules 1.2+,
// espresso-core 3.3+) — Gradle consulta maven-metadata.xml en CADA build y
// Maven Central respondió 429 (Too Many Requests) al job arm64-v8a (los
// otros 3 ABI pasaron: rate-limit por corrida paralela). El pin elimina la
// consulta de metadatos y el riesgo de 429, sin tocar el SDK. La familia
// 1.5.x/3.5.1 es la pareja estable de androidx.test (minSdk 14+, compileSdk
// 33+ — la app usa flutter.minSdkVersion 24 y compileSdk ≥ 34).
subprojects {
    configurations.configureEach {
        resolutionStrategy {
            force("androidx.test:runner:1.5.2")
            force("androidx.test:rules:1.5.0")
            force("androidx.test.espresso:espresso-core:3.5.1")
        }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
