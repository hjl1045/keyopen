import AppKit
import XCTest

final class LaunchTests: XCTestCase {
    func testLaunchAndRelaunchWithLegacySettingsFrameStayInMenuBar() async throws {
        try XCTSkipUnless(CGSessionCopyCurrentDictionary() != nil, "Requires a WindowServer session")

        let id = "com.theautonomes.keyopen.launch-test.\(UUID().uuidString)"
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(id)
        let app = directory.appendingPathComponent("KeyOpen Launch Test.app")
        let executables = app.appendingPathComponent("Contents/MacOS")
        try FileManager.default.createDirectory(at: executables, withIntermediateDirectories: true)
        defer {
            UserDefaults.standard.removePersistentDomain(forName: id)
            try? FileManager.default.removeItem(at: directory)
        }

        let binary = Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
            .appendingPathComponent("KeyOpen")
        try FileManager.default.copyItem(at: binary, to: executables.appendingPathComponent("KeyOpen"))
        let info: [String: Any] = [
            "CFBundleIdentifier": id,
            "CFBundleName": "KeyOpen Launch Test",
            "CFBundleExecutable": "KeyOpen",
            "CFBundlePackageType": "APPL",
            "LSUIElement": true
        ]
        let plist = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try plist.write(to: app.appendingPathComponent("Contents/Info.plist"))
        UserDefaults.standard.setPersistentDomain(
            ["NSWindow Frame com_apple_SwiftUI_Settings_window": "1306 897 900 450 0 0 2560 1410 "],
            forName: id
        )

        for launch in ["launch", "relaunch"] {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            config.createsNewApplicationInstance = true
            let running = try await NSWorkspace.shared.openApplication(at: app, configuration: config)
            defer { if !running.isTerminated { running.forceTerminate() } }
            let deadline = Date().addingTimeInterval(1.5)
            var showedWindow = false
            repeat {
                let windows = try XCTUnwrap(CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID)
                    as? [[String: Any]])
                showedWindow = windows.contains {
                    $0[kCGWindowOwnerPID as String] as? pid_t == running.processIdentifier
                        && $0[kCGWindowLayer as String] as? Int == 0
                }
                if showedWindow { break }
                try await Task.sleep(nanoseconds: 100_000_000)
            } while Date() < deadline && !running.isTerminated
            XCTAssertFalse(showedWindow, "Unexpected normal window on \(launch)")
            XCTAssertTrue(running.isFinishedLaunching)
            XCTAssertEqual(running.activationPolicy, .accessory)

            XCTAssertTrue(running.terminate())
            let quitDeadline = Date().addingTimeInterval(5)
            while !running.isTerminated && Date() < quitDeadline {
                try await Task.sleep(nanoseconds: 100_000_000)
            }
            XCTAssertTrue(running.isTerminated)
        }
    }
}
