plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

if (file("google-services.json").isFile) apply(plugin = "com.google.gms.google-services")

val store = providers.environmentVariable("SALONE_KEYSTORE").orNull
android {
    signingConfigs {
        if (store != null) create("saloneRelease") {
            storeFile = file(store)
            storePassword = providers.environmentVariable("SALONE_STORE_PASSWORD").get()
            keyAlias = providers.environmentVariable("SALONE_KEY_ALIAS").get()
            keyPassword = providers.environmentVariable("SALONE_KEY_PASSWORD").get()
        }
    }
    namespace = "com.example.salone_transport_hub"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.salone_transport_hub"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Distributable release builds require the private upload keystore.
            signingConfig = store?.let { signingConfigs.getByName("saloneRelease") }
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

dependencies {
    implementation(platform("com.google.firebase:firebase-bom:34.0.0"))
    implementation("com.google.firebase:firebase-messaging")
}
