plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.chaquo.python")
}

repositories {
    maven(url = "https://mirrors.cloud.tencent.com/nexus/repository/maven-public/")
    maven(url = "https://mirrors.cloud.tencent.com/gradle/")
    maven(url = "https://maven.aliyun.com/repository/gradle-plugin")
    maven(url = "https://maven.aliyun.com/repository/google")
    maven(url = "https://maven.aliyun.com/repository/public")
    maven(url = "https://maven.aliyun.com/repository/central")
    maven(url = "https://repo.huaweicloud.com/repository/maven/")
    maven(url = "https://maven-central-asia.storage-download.googleapis.com/maven2/")
    maven(url = "https://mirrors.cloud.tencent.com/gradle/")
    maven(url = "https://www.jitpack.io")
    maven { url = uri("https://storage.flutter-io.cn/download.flutter.io") }
    google()
    mavenCentral()
}


android {
    namespace = "com.zemin.music.music_downloader"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = "11"
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.zemin.music.music_downloader"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }
}

flutter {
    source = "../.."
}

chaquopy {
    defaultConfig {
        version = "3.12"
        providers.gradleProperty("chaquopy.buildPython").orNull?.let { buildPython(it) }
        pip {
            install("pycryptodomex==3.21.0")
            install("requests==2.32.5")
            install("json-repair==0.58.6")
            install("fake-useragent==2.2.0")
            install("beautifulsoup4==4.14.3")
            install("lxml==5.3.0")
            install("bleach==6.3.0")
            install("mutagen==1.47.0")
            install("tinytag==2.2.1")
            install("rich==14.3.3")
            install("prettytable==3.17.0")
            install("click==8.1.8")
            install("emoji==2.15.0")
            install("cryptography==42.0.8")
            install("pathvalidate==3.3.1")
            install("tabulate==0.10.0")
            install("m3u8==6.0.0")
            install("ytmusicapi==1.11.5")
            install("platformdirs==4.9.4")
            install("prompt-toolkit==3.0.52")
            install("brotli==1.1.0")
            install("filetype==1.2.0")
            install("puremagic==2.1.1")
            install("websocket-client==1.8.0")
            install("aigpy==2022.7.8.1")
        }
    }
}
