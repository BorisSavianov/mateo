#if MATEO_TEST
import BoardUI
import ChessCore
import Observation
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// A board for two, without clocks or saving: for the checks and the measurements.
@MainActor
@Observable
final class BoardModel {
    let board: BoardController
    var confirmingRestart = false
    private(set) var justCopied = false
    @ObservationIgnored private var copiedTask: Task<Void, Never>?

    init(game: Game = TestHooks.startingGame) {
        board = BoardController(game: game)
    }

    /// Asks first when there are moves to lose.
    func startAgain() {
        if board.game.moves.isEmpty {
            board.restart()
        } else {
            confirmingRestart = true
        }
    }

    func copyPosition() {
        let fen = board.game.position.fen
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(fen, forType: .string)
        #else
        UIPasteboard.general.string = fen
        #endif
        justCopied = true
        copiedTask?.cancel()
        copiedTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { justCopied = false }
        }
    }
}
#endif
