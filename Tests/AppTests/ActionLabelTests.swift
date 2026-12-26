#if os(iOS) // the Mac has no larger text sizes to grow to
import SwiftUI
import Testing
@testable import MateoTest

/// A button's symbol and its words never lie on top of each other, however large the text.
@MainActor @Suite struct ActionLabelTests {
    private func height(_ view: some View) throws -> CGFloat {
        let renderer = ImageRenderer(content: view.environment(\.dynamicTypeSize, .accessibility5).fixedSize())
        return CGFloat(try #require(renderer.cgImage).height)
    }

    @Test(arguments: ["arrow.up.arrow.down", "doc.on.doc", "arrow.counterclockwise"])
    func theSymbolHasRoomAtTheLargestText(symbol: String) throws {
        let alone = try height(Image(systemName: symbol).imageScale(.large))
        let words = try height(Text(verbatim: "Copy").font(.custom("Futura-Medium", size: 15, relativeTo: .subheadline)))
        #expect(try height(ActionLabel(title: "Copy", symbol: symbol)) >= alone + words)
    }

    private final class Found {
        var texts = 0
        var cutOff = 0
    }

    /// The smallest iPhone's width, and about the height the buttons get under a full-width board.
    @Test(arguments: [DynamicTypeSize.xLarge, .xxLarge, .xxxLarge])
    func theWordsStayWholeAtLargerText(size: DynamicTypeSize) async throws {
        let found = Found()
        let bar = ActionBar(model: BoardModel())
            .frame(width: 375, height: 95)
            .environment(\.dynamicTypeSize, size)
            .onPreferenceChange(Text.LayoutKey.self) { layouts in
                MainActor.assumeIsolated {
                    found.texts = layouts.count
                    found.cutOff = layouts.filter(\.layout.isTruncated).count
                }
            }
        _ = ImageRenderer(content: bar).cgImage
        try await Task.sleep(for: .seconds(0.2))
        #expect(found.texts >= 3, "the buttons' words were laid out")
        #expect(found.cutOff == 0)
    }
}
#endif
