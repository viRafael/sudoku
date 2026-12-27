import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Assinatura de release: lida de android/key.properties, que nunca vai para o
// repositório. No CI esse arquivo é escrito a partir dos GitHub Secrets.
// Sem ele, o build de release falha: um APK oficial com a chave de debug não
// instala por cima do que já está no celular de quem joga.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKey = keystorePropertiesFile.exists()
if (hasReleaseKey) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Só estes builds de release saem com a chave de debug, e sempre a pedido: os
// apps à parte (medicao, teste e teste32) e a validação do CI (chaveDebug). Para pedir,
// ORG_GRADLE_PROJECT_<nome>=true no ambiente.
val useDebugKey =
    listOf("medicao", "teste", "teste32", "chaveDebug").any { project.hasProperty(it) }

val isTestApp = listOf("teste", "teste32").any { project.hasProperty(it) }

android {
    namespace = "io.github.virafael.sudoku"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.virafael.sudoku"
        // Android 8.0 (RNF11).
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "Sudoku"
        // App de medição (tool/bench): outro ID, para instalar ao lado do
        // Sudoku sem tocar na partida salva.
        if (project.hasProperty("medicao")) {
            applicationIdSuffix = ".medicao"
            manifestPlaceholders["appLabel"] = "Sudoku Medição"
        }
        // App completo com partidas prontas (tool/hint_lab), também à parte.
        if (project.hasProperty("teste")) {
            applicationIdSuffix = ".teste"
            manifestPlaceholders["appLabel"] = "Sudoku Teste"
        }
        // O mesmo, só com o código de 32 bits, ao lado do outro.
        if (project.hasProperty("teste32")) {
            applicationIdSuffix = ".teste32"
            manifestPlaceholders["appLabel"] = "Sudoku Teste 32"
        }
    }

    // Leitor de QR só nos apps de teste, para experimentar a biblioteca antes
    // de ela entrar no oficial (docs/PLANO_1.2.0.md, etapa 7).
    if (isTestApp) {
        sourceSets.getByName("release") {
            manifest.srcFile("src/teste/AndroidManifest.xml")
            kotlin.srcDir("src/teste/kotlin")
        }
    }

    // As bibliotecas dos plugins vêm em todas as arquiteturas. Uma pasta de 64
    // bits faria o Android abrir em 64 um app que só tem o código de 32.
    if (project.hasProperty("teste32")) {
        packaging {
            jniLibs.excludes += setOf("lib/arm64-v8a/**", "lib/x86_64/**", "lib/x86/**")
        }
    }

    signingConfigs {
        if (hasReleaseKey && !useDebugKey) {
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
            // Sem nenhuma das duas fica nulo, e exigirChaveOficial falha antes.
            signingConfig = when {
                useDebugKey -> signingConfigs.getByName("debug")
                hasReleaseKey -> signingConfigs.getByName("release")
                else -> null
            }
        }
    }
}

// Falha no começo de qualquer build de release (APK ou AAB) sem a chave. Os
// builds de debug e profile não passam por aqui.
val exigirChaveOficial = tasks.register("exigirChaveOficial") {
    val missing = !hasReleaseKey && !useDebugKey
    doLast {
        if (missing) {
            throw GradleException(
                "Falta a chave oficial: android/key.properties não existe. " +
                    "Para um APK só de teste, com a chave de debug, defina " +
                    "ORG_GRADLE_PROJECT_chaveDebug=true (veja o CONTRIBUTING.md).",
            )
        }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(exigirChaveOficial)
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

if (isTestApp) {
    dependencies {
        implementation("com.journeyapps:zxing-android-embedded:4.3.0")
    }
}

flutter {
    source = "../.."
}
