import XCTest
import KotlinRuntime
import Repro

final class GreetingTests: XCTestCase {
    func testGreetingReadsComposeStringResource() async throws {
        // Compose looks in <main bundle>/Frameworks/*.framework/composeResources, then <main bundle>/compose-resources.
        print("Bundle.main.resourcePath = \(Bundle.main.resourcePath ?? "nil")")
        let text = try await ExportedKotlinPackages.repro.greeting()
        XCTAssertEqual(text, "Hello from Compose resources")
    }
}
