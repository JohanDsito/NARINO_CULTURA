import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Push (Firebase Cloud Messaging): la configuración del proyecto de Firebase es android/app/google-services.json, que
// no se sube al repositorio (ver docs/PUBLICACION.md). Sin ese archivo (p. ej. en el CI) la app compila igual y el
// push queda apagado.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Firma de publicación: android/key.properties (nunca se sube al repositorio; ver docs/PUBLICACION.md).
// Sin ese archivo (p. ej. en el CI) la versión release se firma con la llave de depuración: sirve para probar,
// no para Google Play.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "uk.narinocultura.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // Identificador en Google Play: no se puede cambiar después de publicar
        applicationId = "uk.narinocultura.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

// Un APK de publicación (firmado con key.properties) sin google-services.json sale con el push apagado y nadie se
// entera: le pasó al APK de la 1.15.0. Por eso, con la llave de publicación, la compilación release exige el archivo.
// En el CI (sin key.properties) y en depuración no cambia nada.
gradle.taskGraph.whenReady {
    val esRelease = allTasks.any { it.name.contains("Release") }
    if (esRelease && keystorePropertiesFile.exists() && !file("google-services.json").exists()) {
        throw GradleException(
            "Falta android/app/google-services.json: sin él, el APK firmado sale sin notificaciones push. " +
                "Ver docs/PUBLICACION.md, sección 1.1."
        )
    }
}
