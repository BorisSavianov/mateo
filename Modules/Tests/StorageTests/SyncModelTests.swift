import Foundation
@testable import Storage
import Testing

@MainActor @Suite struct SyncModelTests {
    let cloud = PretendCloud()

    private func model() throws -> (Device, SyncModel) {
        let device = try Device("aaaaaaaa", cloud)
        return (device, SyncModel(syncer: device.syncer, database: device.database, otherDevice: "iPhone"))
    }

    @Test func eachStateHasItsLine() throws {
        let (_, model) = try model()
        let lines: [(SyncStatus, String?)] = [
            (.on, nil), (.off, nil),
            (.signedOut, "Not syncing. You're signed out of iCloud."),
            (.unavailable, "Not syncing. iCloud isn't available right now."),
            (.otherAccount, "Not syncing. A different iCloud account is signed in."),
            (.emptied, "Not syncing. The app's data was deleted from iCloud."),
            (.full, "Not syncing. Your iCloud storage is full."),
            (.failing, "Not syncing."),
        ]
        for (status, line) in lines {
            model.take(.status(status))
            #expect(model.line == line)
            #expect(model.question == (status == .otherAccount ? .otherAccount : status == .emptied ? .uploadAgain : nil))
        }
    }

    @Test func theOpenGameSaysWhereItWentOn() throws {
        let (_, model) = try model()
        model.follow("x")
        model.take(.changes([.game("y", grew: true, deleted: false), .settings]))
        #expect(model.notice == nil)
        model.take(.changes([.game("x", grew: true, deleted: false)]))
        #expect(model.notice == "Continued on your iPhone")
        model.follow("x")
        #expect(model.notice == nil)
        model.take(.changes([.game("x", grew: false, deleted: true)]))
        #expect(model.notice == "Deleted on your iPhone" && model.openGameWasDeleted)
    }

    /// The board keeps the game you were playing on.
    @Test func aSecondVersionBecomesTheOpenGame() throws {
        let (_, model) = try model()
        model.follow("x")
        model.take(.changes([.game("x", grew: true, deleted: false), .secondVersion(of: "x", id: "z")]))
        #expect(model.openGame == "z" && model.notice == nil)
    }

    @Test func heldRecordsAreCounted() throws {
        let (_, model) = try model()
        #expect(model.heldLines.isEmpty)
        model.held = HeldCounts(newer: 1, unreadable: 2)
        #expect(model.heldLines == ["1 game needs the newer version of this app.", "2 records can't be read."])
        model.held = HeldCounts(newer: 3, unreadable: 1)
        #expect(model.heldLines == ["3 games need the newer version of this app.", "1 record can't be read."])
    }

    @Test func itStartsAndAnswers() async throws {
        let (device, model) = try model()
        try await device.database.set("pace", .string("instant"))
        device.service.sign(.signedIn("me"))
        await model.opened()
        #expect(model.isOn)
        for _ in 0..<200 where device.service.engine?.pending.isEmpty != false { try await Task.sleep(for: .milliseconds(5)) }
        await model.left()
        #expect(cloud.records["settings"] != nil)
        await model.setOn(false)
        for _ in 0..<200 where model.isOn { try await Task.sleep(for: .milliseconds(5)) }
        #expect(!model.isOn)
    }
}
