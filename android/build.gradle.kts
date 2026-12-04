import groovy.lang.Closure
import javax.inject.Inject
import org.gradle.api.Action
import org.gradle.process.ExecOperations
import org.gradle.process.ExecSpec

abstract class Gradle9ExecOps @Inject constructor(
    val execOperations: ExecOperations,
)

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

    // Gradle 9 removed Project.exec(Closure), which breaks Cargokit's
    // cargokit/gradle/plugin.gradle in transitive Flutter plugins
    // (irondash_engine_context, super_native_extensions). Expose a
    // Groovy-callable `exec` property delegating to Gradle 9's ExecOperations.
    val execOps = objects.newInstance(Gradle9ExecOps::class.java).execOperations
    extensions.extraProperties.set(
        "exec",
        object : Closure<Any?>(this, this) {
            @Suppress("unused")
            fun doCall(configClosure: Closure<*>) =
                execOps.exec(
                    Action<ExecSpec> {
                        val copy = configClosure.clone() as Closure<*>
                        copy.delegate = this
                        copy.resolveStrategy = Closure.DELEGATE_FIRST
                        copy.call(this)
                    },
                )

            @Suppress("unused")
            fun doCall(action: Action<ExecSpec>) = execOps.exec(action)
        },
    )

    // Align legacy plugin subprojects (e.g. irondash_engine_context compileSdk 31)
    // with the app's Flutter compileSdk so AndroidX AAR metadata checks pass.
    if (project.name != "app") {
        afterEvaluate {
            val appAndroid = rootProject.project(":app").extensions.findByName("android")
            val targetCompileSdk = appAndroid?.javaClass?.methods
                ?.firstOrNull { it.name == "getCompileSdk" && it.parameterCount == 0 }
                ?.invoke(appAndroid) as? Int ?: 37
            val libAndroid = extensions.findByName("android")
            if (libAndroid != null) {
                val getSdk = libAndroid.javaClass.methods
                    .firstOrNull { it.name == "getCompileSdk" && it.parameterCount == 0 }
                val setSdk = libAndroid.javaClass.methods
                    .firstOrNull {
                        it.name == "setCompileSdk" &&
                            it.parameterCount == 1 &&
                            (it.parameterTypes[0] == Int::class.javaObjectType ||
                                it.parameterTypes[0] == Int::class.javaPrimitiveType)
                    }
                val currentSdk = getSdk?.invoke(libAndroid) as? Int ?: 0
                if (currentSdk < targetCompileSdk && setSdk != null) {
                    setSdk.invoke(libAndroid, targetCompileSdk)
                }
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
