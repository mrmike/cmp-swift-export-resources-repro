import org.jetbrains.kotlin.gradle.plugin.mpp.apple.XCFramework

plugins {
    kotlin("multiplatform")
    kotlin("plugin.compose")
    id("org.jetbrains.compose")
}

kotlin {
    // Control: the classic ObjC framework; assembling the XCFramework copies composeResources/ into it.
    val xcf = XCFramework("ReproFramework")
    listOf(iosArm64(), iosSimulatorArm64()).forEach {
        it.binaries.framework {
            baseName = "ReproFramework"
            isStatic = true
            xcf.add(this)
        }
    }

    export {
        @OptIn(org.jetbrains.kotlin.gradle.swiftexport.ExperimentalSwiftExportDsl::class)
        swift {
            moduleName = "Repro"
            swiftPackageIntegration {}
        }
    }

    sourceSets {
        commonMain.dependencies {
            implementation("org.jetbrains.compose.runtime:runtime:1.13.0")
            implementation("org.jetbrains.compose.components:components-resources:1.13.0")
        }
    }
}

compose.resources {
    packageOfResClass = "repro.resources"
}

tasks.register("printNativeBinaries") {
    val lines = kotlin.targets.withType(org.jetbrains.kotlin.gradle.plugin.mpp.KotlinNativeTarget::class.java)
        .flatMap { t -> t.binaries.map { "${t.name}: ${it::class.simpleName} name=${it.name} baseName=${it.baseName}" } }
    doLast { lines.forEach(::println) }
}
