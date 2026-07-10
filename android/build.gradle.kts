allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Some Flutter plugins (flutter_local_notifications, appsflyer_sdk, …) still
// declare a compileSdk lower than what the top-level app uses.  Force every
// module to the app-wide compileSdk 35 so the AGP linker does not fail with
// "AAPT: manifest merger" errors — see gray_part_pitfalls.md §5.
subprojects {
    plugins.withType<com.android.build.gradle.LibraryPlugin>().configureEach {
        extensions.configure<com.android.build.gradle.LibraryExtension>("android") {
            if (compileSdk == null || (compileSdk ?: 0) < 36) {
                compileSdk = 36
            }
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
