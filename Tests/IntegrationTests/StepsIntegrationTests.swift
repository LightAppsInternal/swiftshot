// Steps before the capture (--screen tap=, longpress=, wait=, type=) end to end, without a simulator:
// renders the Steps-* previews of Example/DemoApp (Sources/StepsFixtures.swift), each green once its
// steps reached its state. Opt-in, like the other integration tests:
//   make && SWIFTSHOT_INTEGRATION=1 swift test --filter StepsIntegrationTests

import AppKit
import XCTest

final class StepsIntegrationTests: XCTestCase {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let tool = root.appendingPathComponent("bin/swiftshot").path
    static let env = ProcessInfo.processInfo.environment
    let work = FileManager.default.temporaryDirectory.appendingPathComponent("swiftshot-steps-it-\(ProcessInfo.processInfo.processIdentifier)")

    override func setUpWithError() throws {
        try XCTSkipUnless(Self.env["SWIFTSHOT_INTEGRATION"] == "1", "set SWIFTSHOT_INTEGRATION=1 (needs Xcode, an iOS runtime, `make`)")
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: Self.tool), "run `make` first")
    }

    var device = "iPhone 17 Pro"

    /// Renders these screen rules' previews on `device` (on `ios`, else the newest iOS); returns the exit status and the output.
    func render(_ rules: [String], ios: String? = nil) throws -> (status: Int32, output: String) {
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        let config = work.appendingPathComponent("empty.json")
        try "{}".write(to: config, atomically: true, encoding: .utf8)
        let previews = rules.map { String($0.prefix { $0 != ":" }) }.joined(separator: ",")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: Self.tool)
        p.currentDirectoryURL = Self.root.appendingPathComponent("Example/DemoApp")
        p.arguments = ["run", "--config", config.path, "--project", "DemoApp.xcodeproj", "--scheme", "DemoApp",
                       "--devices", device, "--languages", "en-US", "--previews", previews,
                       "--output", work.appendingPathComponent("shots").path, "--no-html"] + (ios.map { ["--ios", $0] } ?? []) + rules.flatMap { ["--screen", $0] }
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = pipe
        try p.run()
        let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        return (p.terminationStatus, out)
    }

    /// The color at a pixel of a preview's shot, as red, green and blue from 0 to 1.
    func color(_ preview: String, x: Int, y: Int) throws -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        let url = work.appendingPathComponent("shots/en-US/\(device)-\(preview).png")
        let image = try XCTUnwrap(NSBitmapImageRep(data: Data(contentsOf: url)), url.path)
        let c = try XCTUnwrap(image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
        return (c.redComponent, c.greenComponent, c.blueComponent)
    }

    func assertGreen(_ preview: String, x: Int = 90, y: Int = 2400, file: StaticString = #filePath, line: UInt = #line) throws {
        let c = try color(preview, x: x, y: y)
        XCTAssertTrue(c.g > 0.3 && c.g > 2 * c.r, "\(preview) at \(x),\(y) is \(c), not green: its steps did not reach the state", file: file, line: line)
    }

    func testStepsReachTheirState() throws {
        try checkSteps()
    }

    /// iOS 18's SwiftUI takes display links from the screen and their display.
    func testStepsReachTheirStateOnIOS18() throws {
        device = "iPhone 16 Pro"
        try checkSteps(ios: "18")
        // Black behind the sheet's card, as on a device, not the pixels of the preview before it.
        let backdrop = try color("Steps-sheet", x: 90, y: 60)
        XCTAssertTrue(backdrop.r + backdrop.g + backdrop.b < 0.1, "behind the sheet: \(backdrop)")
    }

    func checkSteps(ios: String? = nil) throws {
        let result = try render([
            // A change made in withAnimation lands without display frames.
            "Steps-animated-tap: tap=Go",
            // Also one that a GeometryReader animates a frame later.
            "Steps-animated-layout: tap=Go",
            // Also in a sheet and a cover, whose content the preview's no-animation transaction misses.
            "Steps-sheet: tap=Go",
            "Steps-cover: tap=Go",
            // A menu item runs its action, the alert it shows comes up, and the text goes through its binding.
            "Steps-menu-alert-type: tap=Options tap=Rename type=go",
            // A point reaches a context menu in a ScrollView, whose content accessibility does not list.
            "Steps-context-menu-point: longpress=201,362 tap=Turn green",
            // "#2" counts the matches on screen from the top.
            "Steps-second-match: tap=Pick#2",
            // A step waits for content that comes up late.
            "Steps-wait: wait=Ready tap=Ready",
            // Also for a control on screen to be enabled.
            "Steps-wait-enabled: wait=Go tap=Go",
        ], ios: ios)
        XCTAssertEqual(result.status, 0, result.output.suffix(4000).description)
        for preview in ["Steps-animated-tap", "Steps-sheet", "Steps-cover", "Steps-menu-alert-type",
                        "Steps-context-menu-point", "Steps-second-match", "Steps-wait", "Steps-wait-enabled"] {
            try assertGreen(preview)
        }
        try assertGreen("Steps-animated-layout", x: 1100)
        let left = try color("Steps-animated-layout", x: 90, y: 2400)
        XCTAssertTrue(left.r > 2 * left.g, "the green half left the left side: \(left)")
    }

    /// Every step on SwiftUI and UIKit controls in their containers (StepsFixtures.swift, Matrix):
    /// each preview turns green once its steps reached its state.
    static let matrix = [
        "Steps-SwiftUI-nav-button: tap=Go",
        "Steps-SwiftUI-nav-link: tap=Open",
        "Steps-SwiftUI-toolbar: tap=Go",
        "Steps-SwiftUI-toolbar-menu: tap=More tap=Turn green",
        "Steps-SwiftUI-toolbar-wait-enabled: wait=Next tap=Next",
        "Steps-SwiftUI-tab-button: tap=Go",
        "Steps-SwiftUI-tab-switch: tap=Second",
        "Steps-SwiftUI-cover-over-tab: tap=Go",
        "Steps-SwiftUI-sheet-bottom: tap=Go",
        "Steps-SwiftUI-sheet-field: type=go",
        "Steps-SwiftUI-sheet-wait: wait=Ready tap=Ready",
        "Steps-SwiftUI-list-row: tap=Row 6",
        "Steps-SwiftUI-list-context: longpress=Row 3 tap=Turn green",
        "Steps-SwiftUI-scroll-point: tap=201,460",
        // A label inside a ScrollView, also after a scroll.
        "Steps-SwiftUI-scroll-label: scroll=100 tap=Go",
        "Steps-SwiftUI-context: longpress=Hold tap=Turn green",
        "Steps-SwiftUI-dialog: tap=Ask tap=Yes",
        "Steps-SwiftUI-alert: tap=Ask tap=Yes",
        "Steps-SwiftUI-field: type=go",
        "Steps-SwiftUI-toggle: tap=Switch",
        "Steps-SwiftUI-segmented: tap=B",
        "Steps-SwiftUI-present-sheet: tap=Show",
        "Steps-SwiftUI-present-cover: tap=Show",
        "Steps-SwiftUI-uibutton: tap=Go",
        "Steps-SwiftUI-tap-gesture: tap=Card",
        "Steps-SwiftUI-tap-gesture-scroll: tap=201,460",
        "Steps-SwiftUI-tap-gesture-scroll-label: tap=Card",
        "Steps-SwiftUI-button-style: tap=Go",
        "Steps-SwiftUI-icon-button: tap=Add",
        "Steps-UIKit-button: tap=Go",
        "Steps-UIKit-button-target: tap=Go",
        "Steps-UIKit-second: tap=Pick#2",
        "Steps-UIKit-bar-item: tap=Go",
        "Steps-UIKit-bar-menu: tap=More tap=Turn green",
        "Steps-UIKit-button-menu: tap=More tap=Turn green",
        "Steps-UIKit-nav-pushed: tap=Go",
        "Steps-UIKit-push: tap=Open",
        "Steps-UIKit-present: tap=Show",
        "Steps-UIKit-tab-switch: tap=Second",
        "Steps-UIKit-tab-button: tap=Go",
        "Steps-UIKit-modal-sheet: tap=Go",
        "Steps-UIKit-modal-cover-bottom: tap=Go",
        "Steps-UIKit-cover-over-tab: tap=Go",
        "Steps-UIKit-table-row: tap=Row 6",
        "Steps-UIKit-table-context: longpress=Row 3 tap=Turn green",
        "Steps-UIKit-collection-cell: tap=Item 6",
        "Steps-UIKit-scroll-point: tap=201,460",
        "Steps-UIKit-context: longpress=Hold tap=Turn green",
        "Steps-UIKit-alert: tap=Ask tap=Yes",
        "Steps-UIKit-action-sheet: tap=Ask tap=Yes",
        "Steps-UIKit-alert-field: tap=Ask type=go tap=OK",
        "Steps-UIKit-field: type=go",
        "Steps-UIKit-wait: wait=Ready tap=Ready",
        "Steps-UIKit-wait-enabled: wait=Go tap=Go",
        "Steps-UIKit-switch: tap=Switch",
        "Steps-UIKit-segmented: tap=B",
        "Steps-UIKit-segmented-by-content: tap=B",
        "Steps-UIKit-animated: tap=Go",
        "Steps-UIKit-hosting: tap=Go",
    ]

    func testMatrix() throws {
        try checkMatrix()
    }

    func testMatrixOnIOS18() throws {
        device = "iPhone 16 Pro"
        try checkMatrix(ios: "18")
    }

    /// Lists every preview whose steps failed or did not turn it green, not only the first.
    func checkMatrix(ios: String? = nil) throws {
        let output = try render(Self.matrix, ios: ios).output
        var failures: [String] = []
        for rule in Self.matrix {
            let preview = String(rule.prefix { $0 != ":" })
            guard FileManager.default.fileExists(atPath: work.appendingPathComponent("shots/en-US/\(device)-\(preview).png").path) else {
                let error = output.split(separator: "\n").first { $0.contains("\(preview) (") } ?? "no shot"
                failures.append("\(rule) -> \(error)")
                continue
            }
            let c = try color(preview, x: 90, y: 1500)
            if !(c.g > 0.3 && c.g > 2 * c.r) { failures.append("\(rule) -> not green: \(c)") }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) of \(Self.matrix.count):\n" + failures.joined(separator: "\n"))
    }

    func testAStepThatMissesFailsTheShot() throws {
        let result = try render(["Steps-animated-tap: tap=Missing"])
        XCTAssertNotEqual(result.status, 0, result.output)
        XCTAssertTrue(result.output.contains("tap Missing: 0 element(s) labeled Missing on screen"), result.output)
        XCTAssertFalse(FileManager.default.fileExists(atPath: work.appendingPathComponent("shots/en-US/iPhone 17 Pro-Steps-animated-tap.png").path),
                       "a capture of the screen before the step would pass for the state")
    }

    func testATapOnADisabledControlFailsTheShot() throws {
        let result = try render(["Steps-wait-enabled: tap=Go"])
        XCTAssertNotEqual(result.status, 0, result.output)
        XCTAssertTrue(result.output.contains("tap Go: the element is disabled"), result.output)
    }
}
