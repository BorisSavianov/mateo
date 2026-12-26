import BoardUI
import ChessCore
import SwiftUI
import Testing
@testable import MateoTest

/// Accessibility requirement 6: Bold Text changes what is drawn, also where the app sets its own font.
@MainActor @Suite struct BoldTextTests {
    private func picture(_ view: some View, _ weight: LegibilityWeight, height: CGFloat = 90) throws -> Data {
        let renderer = ImageRenderer(content: view.environment(\.legibilityWeight, weight).frame(width: 320, height: height))
        let image = try #require(renderer.cgImage)
        return try #require(image.dataProvider?.data as Data?)
    }

    private func getsBolder(_ view: some View, height: CGFloat = 90) throws -> Bool {
        try picture(view, .regular, height: height) != picture(view, .bold, height: height)
    }

    /// Without this the tests below would prove nothing: the renderer obeys the setting for the system's font.
    @Test func theSystemFontGetsBolder() throws {
        #expect(try getsBolder(Text(verbatim: "White").font(.title3)))
    }

    /// A face that is missing falls back to the system's, which would pass the tests below by accident.
    @Test(arguments: ["Futura-Medium", "Futura-Bold"])
    func bothFacesAreThere(name: String) {
        #expect(CTFontCopyPostScriptName(CTFontCreateWithName(name as CFString, 12, nil)) as String == name)
    }

    /// The name alone: a tray with no words and no pieces.
    @Test func theNameInATrayGetsBolder() throws {
        #expect(try getsBolder(Tray(side: .white, status: "", captured: [], active: false, boardEdge: nil)))
    }

    /// No symbol: it gets bolder by itself, and would hide words that don't.
    @Test func theWordsUnderAButtonGetBolder() throws {
        #expect(try getsBolder(ActionLabel(title: "Turn board", symbol: "")))
    }

    @Test(arguments: [BoardView.Style.plain, .framed])
    func theBoardsCoordinatesGetBolder(style: BoardView.Style) throws {
        #expect(try getsBolder(BoardView(controller: BoardController(), style: style), height: 320))
    }
}
