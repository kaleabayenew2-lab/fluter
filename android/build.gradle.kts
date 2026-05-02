import org.gradle.api.tasks.Delete
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile
import com.android.build.gradle.LibraryExtension
import java.io.File
import org.gradle.api.tasks.compile.JavaCompile
import org.gradle.api.JavaVersion

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()

rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}

/* =========================
   ALIGN JAVA + KOTLIN → JVM 11
   ========================= */

subprojects {

    // Namespace fallback for libraries
    plugins.withId("com.android.library") {
        extensions.findByType(LibraryExtension::class.java)?.apply {
            if (this.namespace.isNullOrBlank()) {
                this.namespace = "com.example.findmed_mobile"
            }
        }
    }

    // Kotlin compile config → JVM 11
    val configureKotlin: () -> Unit = {
        tasks.withType(KotlinCompile::class.java).configureEach {
            compilerOptions {
                jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
                freeCompilerArgs.addAll(listOf("-Xjvm-default=all"))
            }
        }
    }

    plugins.withId("org.jetbrains.kotlin.android") { configureKotlin() }
    plugins.withId("org.jetbrains.kotlin.jvm") { configureKotlin() }

    // Java compile config → VERSION_11
    tasks.withType(JavaCompile::class.java).configureEach {
        sourceCompatibility = JavaVersion.VERSION_11.toString()
        targetCompatibility = JavaVersion.VERSION_11.toString()
    }
}

/* =========================
   CLEAN TASK
   ========================= */

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
