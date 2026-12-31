extension Course {
    static let middlegame = [whatNow, idlePiece, pawnsStay, pawnBreaks, space, openFiles, outposts, attackTheKing, trades]

    static let whatNow = Lesson(
        id: "what-now", part: .middlegame, title: "Nothing is hanging: what now?",
        idea: ["First look at what your opponent threatens and what you can take. If there's nothing there, improve your worst piece. If your pieces already stand well, prepare a pawn break or aim for a weak square."],
        positions: [
            LessonPosition(fen: "r1bq1rk1/pp3ppp/2nbpn2/2pp4/3P4/2PBPNB1/PP3PPP/RN1QK2R w KQ - 5 8",
                           prompt: "Nothing is hanging. Which piece hasn't started yet?",
                           task: .find(answers: ["b1d2"],
                                       why: "The knight on b1 hasn't moved. From d2 it helps with both c4 and e4."),
                           shows: ["idle"]),
            LessonPosition(fen: "rnbqkbnr/ppp2ppp/4p3/3pP3/3P4/8/PPP2PPP/RNBQKBNR b KQkq - 0 3",
                           prompt: "White has taken space with e5. Strike back in the center.",
                           task: .find(answers: ["c7c5"],
                                       why: "c5 attacks d4, the pawn that holds e5 up. Hit a pawn chain at its base."),
                           shows: ["pawnBreak"]),
            LessonPosition(fen: "r1bqkb1r/5p1p/p1np1p2/1p2p3/4P3/N1N5/PPP2PPP/R2QKB1R w KQkq - 0 10",
                           prompt: "Find the square Black can never guard with a pawn.",
                           task: .find(answers: ["c3d5"],
                                       why: "No black pawn can advance to attack d5, so a knight there is hard to shift."),
                           shows: ["outpost"])
        ])

    static let idlePiece = Lesson(
        id: "idle-piece", part: .middlegame, title: "Your idle piece",
        idea: ["An attack with two pieces against five is no attack. Before you start anything, find the piece that does the least and give it work. Rooks count too: they join last and need open files."],
        positions: [
            LessonPosition(fen: "r1bq1rk1/2pnbppp/p2p1n2/1p2p3/3PP3/1BP2N1P/PP3PP1/RNBQR1K1 w - - 1 11",
                           prompt: "Your queenside pieces haven't joined in. Bring one into play.",
                           task: .find(answers: ["b1d2", "c1g5"],
                                       why: "From d2 the knight can go on to f1 and then to g3 or e3, and your c3 pawn keeps its job. Bg5 works too, and leans on the knight on f6."),
                           shows: ["idle"]),
            LessonPosition(fen: "rn1q1rk1/1bp1bppp/p3pn2/1p6/3P4/5NP1/PPQ1PPBP/RNB2RK1 w - - 2 10",
                           prompt: "Finish developing. Which bishop is still at home?",
                           task: .find(answers: ["c1d2", "c1f4", "c1g5"],
                                       why: "The bishop comes out, and then only the knight is left to develop. Any square where it does something beats c1."),
                           shows: ["idle"]),
            LessonPosition(fen: "r4rk1/ppp2ppp/8/8/8/8/PPP2PPP/R4RK1 w - - 0 1",
                           prompt: "Only rooks and pawns are left. Give a rook some work.",
                           task: .find(answers: ["a1d1", "f1d1", "f1e1", "a1e1"],
                                       why: "A rook belongs on a file with no pawn in the way, where it reaches the other side of the board."),
                           shows: ["idle", "openFile"])
        ])

    static let pawnsStay = Lesson(
        id: "pawns-stay", part: .middlegame, title: "Pawns don't go back",
        idea: ["A piece that went the wrong way can come back. A pawn can't, and each pawn move leaves behind squares it will never guard again. When a pawn move tempts you, first look for a piece move that does the job."],
        positions: [
            LessonPosition(fen: "r2qk2r/ppp2ppp/2np1n2/2b1p2b/2B1P3/2NP1N1P/PPP2PP1/R1BQ1RK1 w kq - 1 8",
                           prompt: "g4 would chase the bishop and open up your king. Find a piece move instead.",
                           task: .find(answers: ["c3a4", "c3d5", "c1g5"],
                                       why: "The pawns in front of your king stay where they are. After g4 they could never guard f4 and h4 again.")),
            LessonPosition(fen: "rnbq1rk1/p1p1bppp/1p2pn2/3p4/2PP1B2/2N1PN2/PP3PPP/R2QKB1R w KQ - 0 7",
                           prompt: "c5 would gain space but let go of the tension. Develop instead.",
                           task: .find(answers: ["f1d3", "f1e2"],
                                       why: "The pawns on c4 and d5 haven't settled the center yet. You can push or trade later, but you can't take a push back.")),
            LessonPosition(fen: "rnbq1rk1/1p2bppp/p2p1n2/4p3/4P3/1NN5/PPP1BPPP/R1BQ1RK1 w - - 4 9",
                           prompt: "f4 looks active. What can a piece do first?",
                           task: .find(answers: ["c1e3", "d1d3", "f1e1"],
                                       why: "Developing keeps every choice open. f4 can still come, when your pieces are ready for the lines it opens."))
        ])

    static let pawnBreaks = Lesson(
        id: "pawn-breaks", part: .middlegame, title: "Pawn breaks",
        idea: ["A pawn break is a pawn move that attacks one of their pawns and opens lines. Get your pieces behind it before you make it. A break that opens lines for their pieces instead of yours is worse than waiting."],
        positions: [
            LessonPosition(fen: "rq2kb1r/1b1n1ppp/p3pn2/1pp5/3P4/1BN1PN2/PP2QPPP/R1BR2K1 w kq - 6 11",
                           prompt: "Their king is still in the middle. Open the center.",
                           task: .find(answers: ["d4d5"],
                                       why: "d5 hits e6 while your rook and queen stand behind the center and Black hasn't castled."),
                           shows: ["pawnBreak"]),
            LessonPosition(fen: "rnbq1rk1/ppp1ppbp/3p1np1/8/2PPP3/2N2N2/PP2BPPP/R1BQK2R b KQ - 3 6",
                           prompt: "You've developed and castled. Now challenge the center.",
                           task: .find(answers: ["e7e5", "c7c5"],
                                       why: "Either break challenges d4, e5 from the front and c5 from the side. The bishop on g7 and the knight on f6 stood ready.")),
            LessonPosition(fen: "r1bq1rk1/pppnnpbp/3p2p1/3Pp3/2P1P3/2NN4/PP2BPPP/R1BQ1RK1 b - - 4 10",
                           prompt: "The center is locked. Where can Black still open it?",
                           task: .find(answers: ["f7f5"],
                                       why: "With the center closed, the break comes from the side. f5 attacks e4 and opens a way for the rook on f8."),
                           shows: ["pawnBreak"])
        ])

    static let space = Lesson(
        id: "space", part: .middlegame, title: "More space, less space",
        idea: ["Pawns further up the board give your pieces room and take it from theirs. With more space, keep pieces on, so that theirs stay in each other's way. With less space, trade pieces or break their pawns to get some back."],
        positions: [
            LessonPosition(fen: "rq3rk1/1b1nbppp/pp1ppn2/8/2PQP3/1PN2NP1/PB3PBP/R2R2K1 w - - 3 13",
                           prompt: "You have more room. Improve a piece and keep the pieces on.",
                           task: .find(answers: ["d4e3", "a1c1"],
                                       why: "Black's pieces are short of squares. Every trade would make room for the rest, so improve quietly."),
                           shows: ["space"]),
            LessonPosition(fen: "r2q1rk1/pp1bppbp/2np1np1/8/2PNP3/2N1B3/PP2BPPP/R2Q1RK1 w - - 4 10",
                           prompt: "Black would like to trade knights on d4. Don't let a trade free their game.",
                           task: .find(answers: ["d4c2", "d4b3"],
                                       why: "From c2 or b3 the knight avoids the trade. With more space, each piece left on the board crowds Black a little more.")),
            LessonPosition(fen: "r1bq1rk1/ppp1npbp/3p1np1/3Pp3/2P1P3/2N2N2/PP2BPPP/R1BQ1RK1 w - - 1 9",
                           prompt: "Your space is on the queenside. Get ready to use it.",
                           task: .find(answers: ["f3e1", "b2b4", "a2a3"],
                                       why: "Play where your pawns point: b4 and c5, or first a knight to d3 to back them up.")),
            LessonPosition(fen: "r1bqk2r/pp1pppbp/2n2np1/8/2PNP3/2N1B3/PP3PPP/R2QKB1R b KQkq - 4 7",
                           prompt: "Black is short of room. Find a way to trade some pieces.",
                           task: .find(answers: ["f6g4", "c6d4"],
                                       why: "Nxd4 trades knights at once, and Ng4 gets a trade too: after Qxg4, Black takes on d4. With fewer pieces, the lack of room matters less."))
        ])

    static let openFiles = Lesson(
        id: "open-files", part: .middlegame, title: "Open files",
        idea: ["A file with no pawns is open, and a file with only their pawn on it is half-open for you. Rooks belong on both, because nothing of yours stands in their way. The prize at the end of the file is the seventh rank, where their pawns still start."],
        positions: [
            LessonPosition(fen: "r4rk1/ppqn1ppp/2pb1n2/3p2B1/3P2b1/2PB1N2/PPQN1PPP/R4RK1 w - - 2 11",
                           prompt: "The e-file is open. Use it.",
                           task: .find(answers: ["a1e1", "f1e1"],
                                       why: "The rook on e1 takes the open file, and the other rook can join it."),
                           shows: ["openFile"]),
            LessonPosition(fen: "r2q1rk1/1p1nbppp/p2pbn2/4p3/P3P3/1NN1B3/1PPQBPPP/R4RK1 b - - 0 11",
                           prompt: "Black's c-pawn is gone. Where does a rook go?",
                           task: .find(answers: ["a8c8"],
                                       why: "On c8 the rook takes the half-open file, and it will press on c2 once the way opens."),
                           shows: ["halfOpenFile"]),
            LessonPosition(fen: "r5k1/pp3ppp/8/8/8/8/PP3PPP/3R2K1 w - - 0 1",
                           prompt: "Your rook has the open file. Go in.",
                           task: .find(answers: ["d1d7"],
                                       why: "On the seventh rank the rook attacks b7, and Black has to defend instead of playing."),
                           shows: ["openFile"])
        ])

    static let outposts = Lesson(
        id: "outposts", part: .middlegame, title: "Outposts and weak pawns",
        idea: ["An outpost is a square in their half that your pawn protects and their pawns can never attack. A pawn that no other pawn can protect is a target, as isolated and doubled pawns often are. Stand a piece in front of it or aim your pieces at it."],
        positions: [
            LessonPosition(fen: "rn1q1rk1/1p2bppp/p2pbn2/4p3/4P3/1NN1B3/PPP1BPPP/R2Q1RK1 w - - 6 10",
                           prompt: "Black's d6 pawn leaves a hole in front of it. Fill it.",
                           task: .find(answers: ["c3d5"],
                                       why: "Black's c-pawn is gone and the e-pawn has moved past, so no pawn can advance to push a knight off d5."),
                           shows: ["outpost"]),
            LessonPosition(fen: "r1bqr1k1/pp2bpp1/2n2n1p/3p4/3N4/2N1B1P1/PP2PPBP/R2Q1RK1 w - - 2 12",
                           prompt: "Black's d5 pawn has no neighbors. Put pressure on it.",
                           task: .find(answers: ["a1c1", "d1b3"],
                                       why: "d5 has no pawn beside it, so pieces have to guard it. Add attackers and keep your knight in front of it."),
                           shows: ["isolatedPawn"]),
            LessonPosition(fen: "r1bq1rk1/p2p1ppp/1pn1pn2/2p5/2PPP3/P1PB4/4NPPP/R1BQ1RK1 b - - 0 10",
                           prompt: "White's c-pawns are doubled. Get a knight ready to attack the front one.",
                           task: .find(answers: ["f6e8"],
                                       why: "No white pawn can protect c4. The knight heads for d6, and Na5 and Ba6 can follow: three attackers on one pawn."),
                           shows: ["doubledPawn"])
        ])

    static let attackTheKing = Lesson(
        id: "attack-the-king", part: .middlegame, title: "Attack the king, or not yet",
        idea: ["An attack works when more of your pieces take part than theirs can defend, most of all when their king has lost pawns in front of it. Before you start, make sure your own king is safe. If it isn't time yet, bring another piece first."],
        positions: [
            LessonPosition(fen: "r4rk1/ppqb1p2/4p3/n6p/8/2NB4/PPP1Q1PP/3R1R1K w - - 0 1",
                           prompt: "Black's king has lost its cover and has little help. Strike.",
                           task: .find(answers: ["e2h5", "d3h7", "f1f6"],
                                       why: "Your queen, rook and bishop all reach the king, and only the rook on f8 is near to defend it."),
                           shows: ["bareKing"]),
            LessonPosition(fen: "r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQK2R w KQkq - 1 5",
                           prompt: "Ng5 is tempting, but it isn't time yet. What comes first?",
                           task: .find(answers: ["e1g1", "c2c3", "b1d2"],
                                       why: "Nothing is weak around Black's king yet. Make your own king safe and develop first.")),
            LessonPosition(fen: "2rq1rk1/pb2bp2/1p2pn1p/8/3P4/P1NB1N2/1P3PPP/2RQR1K1 w - - 0 1",
                           prompt: "Black's king has lost its g-pawn. Bring a piece closer.",
                           task: .find(answers: ["f3e5"],
                                       why: "From e5 the knight joins in, and your queen gets a way to g4 or h5."))
        ])

    static let trades = Lesson(
        id: "trades", part: .middlegame, title: "Which pieces to trade",
        idea: ["Every trade helps one side more than the other. Trade their pieces that work well and keep yours that do. When you're ahead in material, trade pieces rather than pawns, so that the extra one counts."],
        positions: [
            LessonPosition(fen: "3q1rk1/5pp1/7p/8/8/2N5/5PPP/3Q1RK1 w - - 0 1",
                           prompt: "You're a knight up. Make it count.",
                           task: .find(answers: ["d1d8"],
                                       why: "With the queens off, Black has little to hit back with, and your extra knight counts for more.")),
            LessonPosition(fen: "r2q1rk1/pp2bppp/8/2p5/3nP3/2N1B3/PP3PPP/R2Q1RK1 w - - 0 1",
                           prompt: "The knight on d4 is Black's best piece. Deal with it.",
                           task: .find(answers: ["e3d4"],
                                       why: "A knight that strong is worth your bishop. Without it Black's game loses its grip.")),
            LessonPosition(fen: "r2q1rk1/1p2bppp/p2p4/3Np3/4P3/8/PPP2PPP/R2Q1RK1 w - - 0 1",
                           prompt: "You could take the bishop on e7. Is there something better?",
                           task: .find(answers: ["d1d3", "d1e2", "b2b3", "c2c4"],
                                       why: "Your knight on d5 is far better than their bishop, which its own pawns shut in. Keep it and improve something else."))
        ])
}
