import Foundation
import Repro

// Headless check: the app prints the result of reading a Compose string resource and exits.
@main
struct ReproApp {
    static func main() async {
        do {
            let text = try await ExportedKotlinPackages.repro.greeting()
            print("REPRO_RESULT OK: \(text)")
        } catch {
            print("REPRO_RESULT FAILED: \(error)")
        }
        exit(0)
    }
}
