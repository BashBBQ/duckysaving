import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma di release: android/key.properties (fuori da git) punta al keystore
// salvato fuori dal repository. Se il file manca la build di release
// fallisce; per una prova si può accettare la firma di debug con
// -PaccettaFirmaDebug=true (flutter build apk -P accettaFirmaDebug=true).
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
val accettaFirmaDebug =
    providers.gradleProperty("accettaFirmaDebug").orNull == "true"
if (!keystorePropertiesFile.exists() && !accettaFirmaDebug) {
    tasks.configureEach {
        if (name == "preReleaseBuild") {
            outputs.upToDateWhen { false }
            doFirst {
                throw GradleException(
                    "Manca android/key.properties: la build di release non " +
                        "si firma con la chiave di debug. Copia il file con il " +
                        "keystore di release oppure, solo per una prova da non " +
                        "pubblicare, aggiungi -PaccettaFirmaDebug=true " +
                        "(con Flutter: -P accettaFirmaDebug=true).",
                )
            }
        }
    }
}

android {
    namespace = "io.github.bashbbq.duckysaving"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "io.github.bashbbq.duckysaving"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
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

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
