import Foundation
import Testing
@testable import MateoTest

/// What the app has to carry before it is given to others.
@MainActor @Suite struct ReleaseTests {
    @Test func theVersionIsTheRelease() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == "1.0.0")
    }

    @Test func theLicencesThatAskForTheirTextAreInTheApp() {
        #expect(AboutScreen.Part.all.compactMap(\.file) == ["GPL-3.0", "GPL-3.0", "AGPL-3.0", "GRDB"])
        for part in AboutScreen.Part.all where part.file != nil {
            #expect(!part.paragraphs.isEmpty, "\(part.id)")
        }
    }

    @Test func aboutLeadsToThePrivacyPolicySupportAndSource() {
        #expect(AboutScreen.Page.all.map(\.address.absoluteString) == [
            "https://mateo-chess.vercel.app/privacy",
            "https://mateo-chess.vercel.app/support",
            "https://github.com/BorisSavianov/mateo",
        ])
    }

    @Test func thePrivacyManifestSaysNothingIsCollected() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let manifest = try #require(NSDictionary(contentsOf: url))
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
        #expect((manifest["NSPrivacyCollectedDataTypes"] as? [Any])?.isEmpty == true)
    }
}
