import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasKeystoreProperties = keystorePropertiesFile.exists()
if (hasKeystoreProperties) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

val requireReleaseSigning =
    (project.findProperty("requireReleaseSigning")?.toString()?.equals("true", ignoreCase = true) == true) ||
    (System.getenv("CI")?.equals("true", ignoreCase = true) == true)

android {
    namespace = "org.termolab.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "org.termolab.app"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        ndk {
            abiFilters.clear()
            abiFilters += listOf("arm64-v8a", "x86_64")
        }
    }

    packaging {
        jniLibs {
            excludes += setOf("**/armeabi-v7a/**", "**/armeabi/**")
        }
    }

    signingConfigs {
        if (hasKeystoreProperties) {
            create("release") {
                val storeFilePath = keystoreProperties.getProperty("storeFile")
                if (storeFilePath.isNullOrBlank()) {
                    throw GradleException("android/key.properties içinde 'storeFile' alanı eksik.")
                }
                storeFile = rootProject.file(storeFilePath)
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            if (hasKeystoreProperties) {
                signingConfig = signingConfigs.getByName("release")
            } else if (requireReleaseSigning) {
                throw GradleException(
                    "Üretim imzası zorunlu (-PrequireReleaseSigning=true veya CI=true) ancak android/key.properties bulunamadı. " +
                    "Detaylar için v2/docs/V2_MOBILE_ANDROID_IMZA_REHBERI.md dosyasına bakın."
                )
            } else {
                logger.warn(
                    "UYARI: android/key.properties bulunamadı; lokal QA için debug imza anahtarı kullanılıyor. " +
                    "Üretim/CI derlemesi için -PrequireReleaseSigning=true ve key.properties kullanın."
                )
                signingConfig = signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}
