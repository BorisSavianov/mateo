import ChessCore
import Foundation
import Storage

// SaveUntilKilled <folder>: plays one endless game of random moves and takebacks, and prints how many events
// are saved after each save. The test closes it by force and looks at what is left.
let database = try await GameDatabase.open(in: URL(filePath: CommandLine.arguments[1]), keptDeviceID: nil)
let game = GameRecord.againstComputer(id: "0123456789abcdef0123456789abcdef", begun: Date(), clock: "600+0", human: .white,
                                      computer: ComputerPlayer(setting: 1067, label: 1000))
var board = Game(), events: [String] = [], left: [Int?] = []
// Without the test that started it, it would go on for ever.
let test = getppid()
while getppid() == test {
    if board.moves.count > 2, Int.random(in: 0..<6) == 0 || board.outcome != nil {
        let line = board.moves.dropLast(2)
        board = Game()
        for move in line { try board.play(move) }
        events.append("<2")
        left.append(nil)
    } else {
        let move = board.position.legalMoves().randomElement()!
        try board.play(move)
        if board.outcome != nil {
            board = { var before = Game(); for move in board.moves.dropLast() { try! before.play(move) }; return before }()
            continue
        }
        events.append(move.uci)
        left.append(Int.random(in: 0...600_000))
    }
    try await database.savePlay(of: game, log: events.joined(separator: " "), left: left, now: [1, 2])
    FileHandle.standardOutput.write(Data("\(events.count)\n".utf8))
}
