extension Course {
    static let endgame = [wakeYourKing, passedPawns, rookEndgames]

    static let wakeYourKing = Lesson(
        id: "wake-your-king", part: .endgame, title: "Wake your king",
        idea: ["In the endgame your king is a strong piece, so bring it forward. In pawn endgames the king goes ahead of the pawn, not behind it. When the kings face each other with one square between them and it's their move, you have the opposition and their king must give way."],
        positions: [
            LessonPosition(fen: "8/8/4k3/8/8/4K3/4P3/8 w - - 0 1",
                           prompt: "Take the opposition.",
                           task: .find(answers: ["e3e4"],
                                       why: "The kings face each other with one square between them and Black to move, so Black has to step aside."),
                           shows: ["passedPawn"]),
            LessonPosition(fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
                           prompt: "King or pawn first?",
                           task: .find(answers: ["e1d2", "e1f2"],
                                       why: "The king leads the way. A pawn that runs ahead alone gets stopped.")),
            LessonPosition(fen: "8/8/4k3/8/8/4K3/4P3/8 w - - 0 1",
                           prompt: "Now win it: bring the pawn home.",
                           task: .playOut(.queen))
        ], practice: "pawnEndgame")

    static let passedPawns = Lesson(
        id: "passed-pawns", part: .endgame, title: "Passed pawns",
        idea: ["A passed pawn has no enemy pawn left in front of it or beside it to stop it. Picture a square from the pawn to the rank where it queens: a king outside that square can't catch it. A passed pawn far from the others drags their king away from the rest."],
        positions: [
            LessonPosition(fen: "8/8/8/P4k2/8/8/8/K7 w - - 0 1",
                           prompt: "Can the black king catch your pawn?",
                           task: .find(answers: ["a5a6"],
                                       why: "After a6 the square runs from a6 to c8, and the king on f5 can't get into it in time."),
                           shows: ["passedPawn"]),
            LessonPosition(fen: "8/5pk1/6p1/7p/P6P/6P1/5PK1/8 w - - 0 1",
                           prompt: "Your a-pawn is far from everything else. Use it.",
                           task: .find(answers: ["a4a5"],
                                       why: "Black's king has to walk over to stop it, and meanwhile yours gets at the pawns on the other side."),
                           shows: ["passedPawn"]),
            LessonPosition(fen: "8/5pk1/6p1/7p/P6P/6P1/5PK1/8 w - - 0 1",
                           prompt: "Win this endgame with the help of your a-pawn.",
                           task: .playOut(.queen))
        ], practice: "pawnEndgame")

    static let rookEndgames = Lesson(
        id: "rook-endgames", part: .endgame, title: "Rook endgames",
        idea: ["Rooks belong behind passed pawns, yours or theirs, where they gain room as the pawn goes forward. With your pawn on the seventh and your king in front of it, your rook can build a shelter from checks. To defend, keep your rook on your third rank until the pawn gets there, then check from behind."],
        positions: [
            LessonPosition(fen: "8/r4ppk/7p/P7/8/8/5PPP/1R4K1 w - - 0 1",
                           prompt: "Where does your rook help the a-pawn most?",
                           task: .find(answers: ["b1a1"],
                                       why: "Behind the pawn, your rook gains room with every step it takes, and Black's rook in front of it loses room."),
                           shows: ["passedPawn"]),
            LessonPosition(fen: "1K1k4/1P6/8/8/8/8/r7/2R5 w - - 0 1",
                           prompt: "Win it. Your king needs a shelter from checks.",
                           task: .playOut(.queen)),
            LessonPosition(fen: "4k3/7R/8/4P3/3K4/8/8/r7 b - - 0 1",
                           prompt: "Hold the draw. Where does your rook keep their king back?",
                           task: .find(answers: ["a1a6"],
                                       why: "On your third rank the rook stops White's king from coming forward. This is the Philidor defense.")),
            LessonPosition(fen: "4k3/7R/r7/4P3/3K4/8/8/8 b - - 0 1",
                           prompt: "Hold the position against White's king and pawn.",
                           task: .playOut(.hold(moves: 20)))
        ], practice: "rookEndgame")
}
