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
