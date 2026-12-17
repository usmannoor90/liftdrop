import Foundation
import Testing
@testable import TapwiseCore

struct UpdateTests {
    private func release(tag: String = "v2.3.0", asset: String = "TouchSnap.zip",
                         url: String = "https://github.com/usmannoor90/touchsnap/releases/download/v2.3.0/TouchSnap.zip") -> Data {
        Data("""
        {"tag_name":"\(tag)","body":"### Added\\n- In-app updates","html_url":"https://github.com/usmannoor90/touchsnap/releases/tag/\(tag)",
         "assets":[{"name":"notes.txt","browser_download_url":"https://github.com/x/notes.txt"},
                   {"name":"\(asset)","browser_download_url":"\(url)"}]}
        """.utf8)
    }

    @Test func comparesVersionsByNumberNotText() {
        #expect(updateIsNewer("2.10.0", than: "2.9.1"))
        #expect(updateIsNewer("2.3", than: "2.2.9"))
        #expect(updateIsNewer("v3.0.0", than: "2.9.9"))
        #expect(!updateIsNewer("2.2.0", than: "2.2.0"))
        #expect(!updateIsNewer("2.1.9", than: "2.2.0"))
        #expect(!updateIsNewer("2.3.0", than: "dev"), "a development build never updates itself")
        #expect(!updateIsNewer("garbage", than: "2.2.0"))
    }

    @Test func offersANewerReleaseWithItsZip() throws {
        let offer = try #require(updateOffer(fromRelease: release(), current: "2.2.0"))
        #expect(offer.version == "2.3.0")
        #expect(offer.zip.absoluteString.hasSuffix("/v2.3.0/TouchSnap.zip"))
        #expect(offer.notes.contains("In-app updates"))
        #expect(offer.page.absoluteString.hasSuffix("/tag/v2.3.0"))
    }

    @Test func noOfferWhenUpToDateOrNothingToInstall() {
        #expect(updateOffer(fromRelease: release(), current: "2.3.0") == nil)
        #expect(updateOffer(fromRelease: release(asset: "Other.zip"), current: "2.2.0") == nil)
        #expect(updateOffer(fromRelease: Data("not json".utf8), current: "2.2.0") == nil)
    }

    @Test func downloadsOnlyOverHTTPSFromGitHub() {
        #expect(updateOffer(fromRelease: release(url: "http://github.com/a/TouchSnap.zip"), current: "2.2.0") == nil)
        #expect(updateOffer(fromRelease: release(url: "https://evil.example/TouchSnap.zip"), current: "2.2.0") == nil)
        #expect(updateOffer(fromRelease: release(url: "https://objects.githubusercontent.com/x/TouchSnap.zip"), current: "2.2.0") != nil)
    }
}
