import ChessCore
import SwiftUI
import Testing
@testable import MateoTest

/// The words in a tray are never cut off, however many pieces stand beside them. On the smallest iPhone
/// the board leaves each tray about 90 points of height.
@MainActor @Suite struct TrayTests {
    private final class Found {
        var texts = 0
        var cutOff = 0
    }

    static let fifteen: [PieceKind] = Array(repeating: .pawn, count: 8) + [.knight, .knight, .bishop, .bishop, .rook, .rook, .queen]

    /// Lays the tray out at the width of the smallest iPhone, or of the Mac's narrowest column.
    private func layOut(_ status: String, captured: [PieceKind], width: CGFloat, weight: LegibilityWeight) async throws -> Found {
        let found = Found()
        let tray = Tray(side: .white, status: status, captured: captured, active: false, boardEdge: .top)
            .frame(width: width, height: 90)
            .environment(\.legibilityWeight, weight)
            .onPreferenceChange(Text.LayoutKey.self) { layouts in
                MainActor.assumeIsolated {
                    found.texts = layouts.count
                    found.cutOff = layouts.filter(\.layout.isTruncated).count
                }
            }
        let renderer = ImageRenderer(content: tray)
        _ = renderer.cgImage
        try await Task.sleep(for: .seconds(0.2))
        return found
    }

    @Test(arguments: [375, 336, 210] as [CGFloat], [LegibilityWeight.regular, .bold])
    func theLastMoveStaysWholeBesideFifteenPieces(width: CGFloat, weight: LegibilityWeight) async throws {
        let found = try await layOut("Pawn takes a8, queen, check, 30 points ahead", captured: Self.fifteen, width: width, weight: weight)
        #expect(found.texts >= 2, "the name and the words were laid out")
        #expect(found.cutOff == 0)
    }
}
