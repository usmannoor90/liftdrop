// Finder right-click menu: settings, requests, naming and path rules.
import Foundation
import Testing
@testable import TapwiseCore

@Suite struct RightClickTests {
    @Test func defaultsAreOffWithAllActions() {
        var s = RCSettings.default
        #expect(s.enabled == false)
        #expect(s.items(at: .empty).isEmpty, "main switch off hides everything")
        s.enabled = true
        #expect(s.items(at: .empty) == [.newFile, .newFolder, .copyPath])
        #expect(s.items(at: .folder) == [.newFile, .newFolder, .copyPath, .copyName])
        #expect(s.items(at: .file, extensions: ["txt"]) == [.copyPath, .copyName])
    }

    @Test func placesOnlyWhereTheActionMakesSense() {
        #expect(RCAction.copyName.allowedPlaces == [.folder, .file])
        #expect(RCAction.newFile.allowedPlaces == [.empty, .folder])
        var s = RCSettings.default
        s.enabled = true
        s.rules[.copyName]!.places.insert(.empty)  // not allowed: ignored
        #expect(!s.items(at: .empty).contains(.copyName))
    }

    @Test func actionSwitchedOffOrUntickedPlaceIsHidden() {
        var s = RCSettings.default
        s.enabled = true
        s.rules[.copyName]!.on = false
        s.rules[.copyPath]!.places.remove(.empty)
        #expect(!s.items(at: .file, extensions: ["md"]).contains(.copyName))
        #expect(!s.items(at: .empty).contains(.copyPath))
        #expect(s.items(at: .folder).contains(.copyPath))
    }

    @Test func fileTypesFilterFiles() {
        var s = RCSettings.default
        s.enabled = true
        s.rules[.copyName]!.fileTypes = ["png", "JPG"]
        #expect(s.items(at: .file, extensions: ["png"]).contains(.copyName))
        #expect(s.items(at: .file, extensions: ["jpg", "PNG"]).contains(.copyName), "case-insensitive")
        #expect(!s.items(at: .file, extensions: ["png", "txt"]).contains(.copyName), "every file must match")
        #expect(!s.items(at: .file, extensions: [""]).contains(.copyName), "no extension does not match a list")
        #expect(s.items(at: .folder).contains(.copyName), "folders ignore the file-type list")
    }

    @Test func fileTypesParsedFromText() {
        #expect(rcParseExtensions(" .png, jpg  heic;PNG ") == ["png", "jpg", "heic"])
        #expect(rcParseExtensions("   ") == [])
    }

    @Test func orderIsFollowed() {
        var s = RCSettings.default
        s.enabled = true
        s.order = [.copyPath, .newFolder, .newFile, .copyName]
        #expect(s.items(at: .empty) == [.copyPath, .newFolder, .newFile])
    }

    @Test func newFileTypesCanBeHidden() {
        var s = RCSettings.default
        #expect(s.newFileTypes(in: .code) == [.html, .css, .js, .py, .swift, .sh])
        s.hiddenFileTypes = [.css, .swift]
        #expect(s.newFileTypes(in: .code) == [.html, .js, .py, .sh])
        #expect(s.newFileTypes(in: .text) == [.txt, .rtf, .md])
    }

    @Test func settingsRoundTrip() throws {
        var s = RCSettings.default
        s.enabled = true
        s.rules[.newFolder]!.on = false
        s.rules[.copyPath]!.fileTypes = ["py"]
        s.order = RCAction.allCases.reversed()
        s.hiddenFileTypes = [.rtf]
        let data = try JSONEncoder().encode(s)
        #expect(try JSONDecoder().decode(RCSettings.self, from: data) == s)
    }

    @Test func settingsMissingOrUnknownKeysFallBackToDefaults() throws {
        let json = #"{"enabled":true,"order":["copyName","formatDisk"],"rules":{"copyName":{"on":false}}}"#
        let s = try JSONDecoder().decode(RCSettings.self, from: Data(json.utf8))
        #expect(s.enabled)
        #expect(s.order == [.copyName, .newFile, .newFolder, .copyPath], "unknown dropped, missing appended")
        #expect(s.rules[.copyName]!.on == false)
        #expect(s.rules[.copyName]!.places == RCAction.copyName.allowedPlaces, "missing places = default")
        #expect(s.rules[.newFile] == RCActionRule.default(for: .newFile))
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

    private func tempDir() throws -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("rc-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    @Test func createMakesUniqueFile() throws {
        let d = try tempDir()
        let old = d.appendingPathComponent("untitled.txt")
        try Data("keep me".utf8).write(to: old)
        let url = try rcCreate(RCRequest(action: .newFile, target: d.path, items: [], option: "txt"))
        #expect(url.lastPathComponent == "untitled 2.txt")
        #expect(try Data(contentsOf: url).isEmpty)
        #expect(try String(contentsOf: old, encoding: .utf8) == "keep me", "existing file untouched")
    }

    @Test func createMakesFolder() throws {
        let d = try tempDir()
        let url = try rcCreate(RCRequest(action: .newFolder, target: d.path, items: [], option: nil))
        var isDir: ObjCBool = false
        #expect(url.lastPathComponent == "untitled folder")
        #expect(FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue)
    }

    @Test func createFailsOnMissingTarget() throws {
        let d = try tempDir().appendingPathComponent("gone")
        #expect(throws: (any Error).self) { try rcCreate(RCRequest(action: .newFile, target: d.path, items: [], option: "md")) }
        #expect(!FileManager.default.fileExists(atPath: d.path))
    }

    @Test func createFailsOnReadOnlyFolder() throws {
        let d = try tempDir()
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: d.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: d.path) }
        #expect(throws: (any Error).self) { try rcCreate(RCRequest(action: .newFolder, target: d.path, items: [], option: nil)) }
    }

    @Test func createRejectsUnknownFileType() throws {
        let d = try tempDir()
        #expect(throws: (any Error).self) { try rcCreate(RCRequest(action: .newFile, target: d.path, items: [], option: "../../evil")) }
        #expect(try FileManager.default.contentsOfDirectory(atPath: d.path).isEmpty)
    }

    @Test func fileTypeGroupsCoverEveryTypeOnce() {
        let grouped = RCFileGroup.allCases.flatMap(\.types)
        #expect(grouped.count == RCFileType.allCases.count)
        #expect(Set(grouped) == Set(RCFileType.allCases))
        #expect(RCFileGroup.text.types == [.txt, .rtf, .md])
        #expect(RCFileGroup.code.types == [.html, .css, .js, .py, .swift, .sh])
    }

    @Test func createRichTextIsValidRTF() throws {
        let d = try tempDir()
        let url = try rcCreate(RCRequest(action: .newFile, target: d.path, items: [], option: "rtf"))
        #expect(url.lastPathComponent == "untitled.rtf")
        #expect(try String(contentsOf: url, encoding: .ascii).hasPrefix(#"{\rtf1"#), "TextEdit opens it")
    }

    @Test func createCodeFilesAreEmpty() throws {
        let d = try tempDir()
        for t in [RCFileType.css, .js] {
            let url = try rcCreate(RCRequest(action: .newFile, target: d.path, items: [], option: t.rawValue))
            #expect(url.pathExtension == t.rawValue)
            #expect(try Data(contentsOf: url).isEmpty)
        }
    }

    @Test func pluginkitState() {
        #expect(rcPluginkitIsOn("+    io.github.usmannoor90.Tapwise.FinderExtension(2.0.2)\n") == true)
        #expect(rcPluginkitIsOn("-    io.github.usmannoor90.Tapwise.FinderExtension(2.0.2)\n") == false)
        #expect(rcPluginkitIsOn("     io.github.usmannoor90.Tapwise.FinderExtension(2.0.2)\n") == false, "registered, never switched")
        #expect(rcPluginkitIsOn("  (no matches)\n") == nil, "not registered at all")
    }

    @Test func windowsPath() {
        #expect(rcWindowsPath("/Users/me/a b/c.txt") == #"\Users\me\a b\c.txt"#)
        #expect(rcWindowsPath("/Volumes/New Volume/x") == #"New Volume:\x"#)
        #expect(rcWindowsPath("/Volumes/USB") == #"USB:\"#)
    }
}
