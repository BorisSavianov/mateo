import GameKit
import Observation

/// Apple's leaderboard of puzzle ratings (D-077). The rating is sent only while you're signed in to Game
/// Center. Without that, or without the permission in the build, nothing happens and nothing is shown.
@MainActor
@Observable
final class GameCenter {
    static let leaderboard = "app.mateo.chess.puzzlerating"

    private(set) var isSignedIn = false
    @ObservationIgnored private var rating: Int?
    @ObservationIgnored private var sent: Int?
    @ObservationIgnored private let send: @MainActor (Int) -> Void

    init(send: @escaping @MainActor (Int) -> Void = GameCenter.submit) { self.send = send }

    /// Signs in with the Game Center account the device already has. No sign-in window is ever put in your way.
    func signIn() {
        GKLocalPlayer.local.authenticateHandler = { [weak self] _, _ in
            Task { @MainActor in self?.signedIn(GKLocalPlayer.local.isAuthenticated) }
        }
    }

    func signedIn(_ signedIn: Bool) {
        isSignedIn = signedIn
        if !signedIn { sent = nil }
        offer()
    }

    func rated(_ rating: Int) {
        self.rating = rating
        offer()
    }

    func showLeaderboard() {
        GKAccessPoint.shared.trigger(leaderboardID: Self.leaderboard, playerScope: .global, timeScope: .allTime, handler: nil)
    }

    private func offer() {
        guard isSignedIn, let rating, rating != sent else { return }
        sent = rating
        send(rating)
    }

    static func submit(_ rating: Int) {
        Task { try? await GKLeaderboard.submitScore(rating, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [leaderboard]) }
    }
}
