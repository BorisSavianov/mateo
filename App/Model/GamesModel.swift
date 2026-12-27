import Foundation
import Observation
import Storage

/// The games on the Games screen: what you search for, and as many lines as you have scrolled to.
@MainActor
@Observable
final class GamesModel {
    struct Day: Identifiable {
        let id: String
        let title: String
        var games: [LibraryGame]
    }

    var filter = LibraryFilter()
    private(set) var days: [Day] = []
    /// How many games the filter finds.
    private(set) var found = 0
    /// How many games there are at all, and how many in Recently Deleted.
    private(set) var all = 0
    private(set) var deleted = 0
    private(set) var needNewerApp = 0
    private(set) var months: [String] = []
    private(set) var openings: [String] = []
    private(set) var loaded = false
    private(set) var problem: DatabaseProblem?

    @ObservationIgnored private var games: [LibraryGame] = []
    @ObservationIgnored private var shownFilter: LibraryFilter?
    @ObservationIgnored private var loadingMore = false
    private static let page = 200

    var isFiltered: Bool { filter != LibraryFilter() }

    /// Reads the list again, as far as it was scrolled.
    func reload(_ database: GameDatabase) async {
        let filter = filter
        let limit = shownFilter == filter ? max(Self.page, games.count) : Self.page
        do {
            let games = try await database.library(filter, limit: limit)
            // The lines first: counting them all takes longer, and nothing on screen waits for it.
            guard !Task.isCancelled else { return }
            if loaded { show(games) }
            let found = try await database.libraryCount(filter)
            let all = try await database.libraryCount()
            let deleted = try await database.recentlyDeleted().count
            let needNewerApp = try await database.gamesNeedingNewerApp()
            let months = try await database.months()
            let openings = try await database.openingFamilies()
            guard !Task.isCancelled else { return }
            (self.found, self.all, self.deleted, self.needNewerApp) = (found, all, deleted, needNewerApp)
            (self.months, self.openings) = (months, openings)
            shownFilter = filter
            show(games)
            loaded = true
            problem = nil
        } catch {
            if !Task.isCancelled { problem = error as? DatabaseProblem ?? .other("\(error)") }
        }
    }

    /// The next lines, once the last one comes into view.
    func more(_ database: GameDatabase, after game: LibraryGame) async {
        guard game.id == games.last?.id, games.count < found, !loadingMore else { return }
        loadingMore = true
        defer { loadingMore = false }
        let filter = filter
        guard let next = try? await database.library(filter, from: games.count, limit: Self.page), filter == self.filter else { return }
        show(games + next)
    }

    private func show(_ games: [LibraryGame]) {
        self.games = games
        var days: [Day] = []
        for game in games {
            let title = LibraryWording.day(game.begun)
            if days.last?.title == title {
                days[days.count - 1].games.append(game)
            } else {
                days.append(Day(id: "\(days.count) \(title)", title: title, games: [game]))
            }
        }
        self.days = days
    }
}
