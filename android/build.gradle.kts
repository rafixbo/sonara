allprojects {
    repositories {
        google()
        mavenCentral()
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

// Some plugins (audiotags) still compile against an old SDK, which
// fails AAR metadata checks with current AndroidX. Raise every
// subproject to compileSdk 36; runtime behaviour is governed by
// targetSdk/minSdk, which stay untouched.
gradle.projectsEvaluated {
    subprojects {
        extensions.findByName("android")?.let { androidExt ->
            val setter = androidExt.javaClass.methods.firstOrNull {
                it.name == "setCompileSdk" && it.parameterCount == 1
            }
            setter?.invoke(androidExt, 36)
        }
    }
}
