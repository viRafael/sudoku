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
// apps à parte (medicao e teste) e a validação do CI (chaveDebug). Para pedir,
// ORG_GRADLE_PROJECT_<nome>=true no ambiente.
val useDebugKey =
    listOf("medicao", "teste", "chaveDebug").any { project.hasProperty(it) }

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

flutter {
    source = "../.."
}
