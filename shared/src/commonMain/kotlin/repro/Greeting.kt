package repro

import org.jetbrains.compose.resources.getString
import repro.resources.Res
import repro.resources.greeting

suspend fun greeting(): String = getString(Res.string.greeting)
