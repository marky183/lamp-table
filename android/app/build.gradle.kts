import java.io.File
import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeyProperties = keystorePropertiesFile.exists()
if (hasKeyProperties) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

fun signingValue(property: String, env: String): String? {
    if (hasKeyProperties) {
        return keystoreProperties.getProperty(property)?.takeIf { it.isNotBlank() }
    }
    return System.getenv(env)?.takeIf { it.isNotBlank() }
}

val releaseStorePath = signingValue("storeFile", "LAMP_KEYSTORE_PATH")
val releaseStorePassword = signingValue("storePassword", "LAMP_KEYSTORE_PASSWORD")
val releaseKeyAlias = signingValue("keyAlias", "LAMP_KEY_ALIAS")
val releaseKeyPassword = signingValue("keyPassword", "LAMP_KEY_PASSWORD")
val resolvedStore: File? = releaseStorePath?.let { path ->
    val candidate = File(path)
    if (candidate.isAbsolute) candidate else rootProject.file(path)
}
val hasReleaseKey = resolvedStore != null &&
    resolvedStore.exists() &&
    !releaseStorePassword.isNullOrBlank() &&
    !releaseKeyAlias.isNullOrBlank() &&
    !releaseKeyPassword.isNullOrBlank()

android {
    namespace = "com.broskier.lamp_table"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.broskier.lamp_table"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
                storeFile = resolvedStore
                storePassword = releaseStorePassword
            }
        }
    }

    buildTypes {
        release {
            // Upload key: android/key.properties, or LAMP_KEYSTORE_* env vars.
            // Neither present: debug-sign so local release builds and tests still run.
            signingConfig = if (hasReleaseKey) {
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

tasks.whenTaskAdded {
    if ((name == "bundleRelease" || name == "assembleRelease") && !hasReleaseKey) {
        doFirst {
            logger.warn(
                "Lamp Table: release is debug-signed (no android/key.properties " +
                    "and no LAMP_KEYSTORE_* env). Sideload only. See docs/SIGNING.md.",
            )
        }
    }
}
