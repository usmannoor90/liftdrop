// Finder right-click menu: settings, requests, naming and path rules.
import Foundation
import Testing
@testable import TapwiseCore

@Suite struct RightClickTests {
    @Test func defaultsAreOffWithAllActions() {
        var s = RCSettings.default
        #expect(s.enabled == false)
        #expect(RCAction.allCases.allSatisfy { !s.isOn($0) }, "main switch off hides everything")
        s.enabled = true
        #expect(RCAction.allCases.allSatisfy { s.isOn($0) })
    }

    @Test func disabledActionIsOff() {
        var s = RCSettings.default
        s.enabled = true
        s.actions[.copyName] = false
        #expect(!s.isOn(.copyName))
        #expect(s.isOn(.copyPath))
    }

    @Test func settingsRoundTrip() throws {
        var s = RCSettings.default
        s.enabled = true
        s.actions[.newFolder] = false
        let data = try JSONEncoder().encode(s)
        #expect(try JSONDecoder().decode(RCSettings.self, from: data) == s)
    }

    @Test func settingsMissingKeysFallBackToDefaults() throws {
        let s = try JSONDecoder().decode(RCSettings.self, from: Data(#"{"enabled":true}"#.utf8))
        #expect(s.enabled)
        #expect(s.isOn(.newFile), "an action missing from an older file is on")
    }

    @Test func uniqueURLSkipsTakenNames() {
        let dir = URL(fileURLWithPath: "/tmp/x")
        let taken: Set<String> = ["untitled.txt", "untitled 2.txt", "untitled folder"]
        let exists = { (u: URL) in taken.contains(u.lastPathComponent) }
        #expect(rcUniqueURL(in: dir, base: "untitled", ext: "txt", exists: exists).lastPathComponent == "untitled 3.txt")
        #expect(rcUniqueURL(in: dir, base: "untitled", ext: "md", exists: exists).lastPathComponent == "untitled.md")
        #expect(rcUniqueURL(in: dir, base: "untitled folder", ext: nil, exists: exists).lastPathComponent == "untitled folder 2")
    }

    @Test func requestRoundTripsUnicodePaths() throws {
        let r = RCRequest(action: .newFile, target: "/Volumes/New Volume/naïve 📁", items: ["/Volumes/New Volume/naïve 📁/a:b.txt"], option: "md")
        let s = try #require(r.encoded())
        #expect(RCRequest.decode(s) == r)
    }

    @Test func requestOverLimitIsRejected() {
        let many = (0..<1001).map { "/tmp/\($0)" }
        #expect(RCRequest(action: .copyPath, target: "/tmp", items: many, option: nil).encoded() == nil)
        #expect(RCRequest(action: .copyPath, target: "/tmp", items: Array(many.prefix(1000)), option: nil).encoded() != nil)
    }

    @Test func badRequestDecodesToNil() {
        #expect(RCRequest.decode("not json") == nil)
        #expect(RCRequest.decode(#"{"action":"format-disk","target":"/","items":[]}"#) == nil)
    }

    @Test func windowsPath() {
        #expect(rcWindowsPath("/Users/me/a b/c.txt") == #"\Users\me\a b\c.txt"#)
        #expect(rcWindowsPath("/Volumes/New Volume/x") == #"New Volume:\x"#)
        #expect(rcWindowsPath("/Volumes/USB") == #"USB:\"#)
    }
}
