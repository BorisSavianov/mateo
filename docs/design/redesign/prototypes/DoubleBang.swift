// Direction "Double bang": chess already has a loud voice, !! ? + #, and the app speaks it very large.
import SwiftUI

struct BangLook {
    let paper, ink, soft, hot, onHot, light, dark, white, whiteLine, black, blackLine: Color
    init(dark d: Bool) {
        paper = Color(d ? 0x101012 : 0xECEBE7)
        ink = Color(d ? 0xF2F0E9 : 0x0E0E11)
        soft = Color(d ? 0xB3B1AA : 0x3F3F45)
        hot = Color(d ? 0xFF5836 : 0xD6361A)
        onHot = Color(d ? 0x101012 : 0xFFFFFF)
        light = Color(d ? 0x969C90 : 0xFAF9F4)
        dark = Color(d ? 0x585E55 : 0xAEB5A8)
        white = Color(d ? 0xF7F5EE : 0xFFFFFF)
        whiteLine = Color(0x0E0E11)
        black = Color(0x0E0E11)
        blackLine = Color(d ? 0xEDEBE3 : 0xFFFFFF)
    }
}

private func tall(_ size: CGFloat, _ weight: Font.Weight = .black) -> Font { .system(size: size, weight: weight).width(.compressed) }

private func figure(_ kind: Kind) -> Figure {
    let foot = " M23 90 L23 79 L77 79 L77 90 Z"
    switch kind {
    case .p: return Figure(body: "M35 80 L43 47 L57 47 L65 80 Z" + foot, dots: [(50, 36, 17)])
    case .r: return Figure(body: "M31 80 L31 48 L23 48 L23 16 L37 16 L37 27 L43 27 L43 16 L57 16 L57 27 L63 27 L63 16 L77 16 L77 48 L69 48 L69 80 Z" + foot)
    case .b: return Figure(body: "M37 80 L40 62 C27 51 30 32 50 9 C70 32 73 51 60 62 L63 80 Z" + foot, cut: "M57 21 L65 31 L48 53 L41 47 Z")
    case .q: return Figure(body: "M31 80 L18 26 L36 46 L37 15 L50 43 L63 15 L64 46 L82 26 L69 80 Z" + foot, dots: [(18, 23, 8), (37, 13, 8), (63, 13, 8), (82, 23, 8)])
    case .k: return Figure(body: "M33 80 L33 61 C12 48 21 24 44 33 L44 27 L32 27 L32 15 L44 15 L44 3 L56 3 L56 15 L68 15 L68 27 L56 27 L56 33 C79 24 88 48 67 61 L67 80 Z" + foot)
    case .n: return Figure(body: "M29 80 C29 66 44 61 47 49 C42 54 37 54 34 58 C31 62 24 62 21 58 C18 54 19 49 22 45 C27 38 29 32 33 26 C36 22 40 20 43 19 L45 5 L57 17 C74 23 85 46 75 80 Z" + foot, cut: "M37 30 L49 31 L42 40 Z")
    }
}

private struct BangPiece: View {
    let man: Man
    let look: BangLook
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width / 100
            let shape = Cell(source: figure(man.kind).path)
            ZStack {
                shape.stroke(man.white ? look.whiteLine : look.blackLine, style: StrokeStyle(lineWidth: (man.white ? 8 : 5) * w, lineJoin: .round))
                shape.fill(man.white ? look.white : look.black)
                Cell(source: Draw.path(figure(man.kind).cut)).fill(man.white ? look.whiteLine : look.blackLine)
            }
            .rotationEffect(.degrees(man.fallen ? 90 : 0))
        }
        .padding(1.5)
    }
}

private struct BangBoard<Extra: View>: View {
    let game: Game
    let side: CGFloat
    let look: BangLook
    var check: Square?
    @ViewBuilder var extra: () -> Extra
    var body: some View {
        Board(game: game, side: side, light: look.light, dark: look.dark, coordinates: Color(0x0E0E11)) {
            if let from = game.from { Tint(square: from, side: side, colour: look.hot.opacity(0.35)) }
            if let to = game.to { Tint(square: to, side: side, colour: look.hot.opacity(0.6)) }
            if let check {
                Tint(square: check, side: side, colour: look.hot)
                Frame(square: check, side: side, colour: Color(0x0E0E11), width: 4)
            }
        } piece: { man in
            BangPiece(man: man, look: look)
        } over: {
            extra()
        }
    }
}

private struct Captured: View {
    let kinds: [Kind]
    let white: Bool
    let look: BangLook
    var body: some View {
        HStack(spacing: -5) {
            ForEach(Array(kinds.enumerated()), id: \.offset) { index, kind in
                BangPiece(man: Man(id: index, kind: kind, white: white, at: Square(f: 0, r: 0)), look: look).frame(width: 28, height: 28)
            }
        }
    }
}

private struct Actions: View {
    let titles: [String]
    let colour: Color
    var size: CGFloat = 28
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(colour).frame(height: 3)
            HStack(spacing: 0) {
                ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                    if index > 0 { Rectangle().fill(colour).frame(width: 3) }
                    Text(title).font(tall(size)).frame(maxWidth: .infinity)
                }
            }
            .frame(height: 56)
        }
        .foregroundStyle(colour)
    }
}

struct DoubleBang: View {
    let screen: String
    @Environment(\.colorScheme) private var scheme
    private var look: BangLook { BangLook(dark: scheme == .dark) }

    var body: some View {
        switch screen {
        case "play": play
        case "macgame": macGame
        case "review": review
        case "moment": BangMoment(look: look)
        default: BangPhone(game: .middle, look: look)
        }
    }

    private var play: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Mateo").font(tall(30))
                Spacer()
                Image(systemName: "gearshape.fill").font(.system(size: 22))
            }
            .padding(.horizontal, 16)
            .frame(height: 44)
            Text("Your move.").font(tall(108)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 14)
            Text("About 1000. 9:13 left.").font(tall(28, .semibold)).foregroundStyle(look.soft).padding(.horizontal, 16).padding(.bottom, 10)
            BangBoard(game: .middle, side: 393, look: look) { EmptyView() }
            HStack {
                Text("Continue").font(tall(38))
                Spacer()
                Image(systemName: "arrow.right").font(.system(size: 28, weight: .black))
            }
            .foregroundStyle(look.onHot)
            .padding(.horizontal, 20)
            .frame(height: 68)
            .background(look.hot)
            Actions(titles: ["New game", "Chess clock", "Your Mac"], colour: look.ink, size: 26)
            Rectangle().fill(look.ink).frame(height: 3)
            Spacer(minLength: 0)
            HStack {
                ForEach(["Play", "Puzzles", "Games", "Progress"], id: \.self) { tab in
                    Text(tab).font(tall(20)).lineLimit(1).fixedSize().foregroundStyle(tab == "Play" ? look.paper : look.ink)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(tab == "Play" ? look.ink : .clear, in: Rectangle())
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 8)
        }
        .foregroundStyle(look.ink)
        .background(look.paper.ignoresSafeArea())
    }

    private var macGame: some View {
        HStack(spacing: 0) {
            BangBoard(game: .middle, side: 704, look: look) { EmptyView() }
                .padding(3).background(look.ink)
                .padding(.horizontal, 22).padding(.top, 28)
                .frame(height: 760, alignment: .top)
            Rectangle().fill(look.ink).frame(width: 3)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("About 1000").font(tall(40))
                        Spacer()
                        Text("9:21").font(tall(64))
                    }
                    HStack {
                        Text("Pawn to b5. Philidor Defense.").font(.system(size: 13)).foregroundStyle(look.soft)
                        Spacer()
                        Captured(kinds: [.p, .n], white: true, look: look)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 30)
                .padding(.bottom, 14)
                Rectangle().fill(look.ink).frame(height: 3)
                VStack(spacing: 0) {
                    ForEach(Array([("6", "Bc4", "Nf6"), ("7", "Qb3", "Qe7"), ("8", "Nc3", "c6"), ("9", "Bg5", "b5")].enumerated()), id: \.offset) { index, row in
                        HStack {
                            Text(row.0).foregroundStyle(look.soft).frame(width: 40, alignment: .leading)
                            Text(row.1).frame(width: 120, alignment: .leading)
                            Text(row.2).padding(.horizontal, 6).background(index == 3 ? look.hot.opacity(0.35) : .clear)
                            Spacer()
                        }
                        .font(tall(28, .bold))
                        .frame(height: 36)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                Text("Type a move, such as Nxb5, and press Return").font(.system(size: 12)).foregroundStyle(look.soft).padding(.horizontal, 24).padding(.top, 10)
                Spacer(minLength: 0)
                Rectangle().fill(look.hot).frame(height: 10)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Your move.").font(tall(96)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(look.hot)
                    HStack(alignment: .lastTextBaseline) {
                        Text("9:13").font(tall(120))
                        Spacer()
                        Captured(kinds: [.p, .b], white: false, look: look)
                    }
                    .padding(.bottom, 8)
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                Actions(titles: ["Take back", "Hint", "More"], colour: look.ink, size: 24)
            }
            .frame(width: 424)
        }
        .foregroundStyle(look.ink)
        .frame(width: 1180, height: 760)
        .background(look.paper)
    }

    private var review: some View {
        VStack(spacing: 0) {
            HStack(spacing: 22) {
                Text("‹ Games").font(tall(22)).foregroundStyle(look.soft)
                Text("You won in 17 moves.").font(tall(30))
                Spacer()
                ForEach(["Summary", "Key moments", "All moves"], id: \.self) { tab in
                    Text(tab).font(tall(22)).foregroundStyle(tab == "Key moments" ? look.paper : look.ink)
                        .padding(.horizontal, 12).padding(.vertical, 3)
                        .background(tab == "Key moments" ? look.ink : .clear)
                }
            }
            .padding(.horizontal, 24)
            .frame(height: 64)
            Rectangle().fill(look.ink).frame(height: 3)
            HStack(alignment: .top, spacing: 0) {
                BangBoard(game: .sacrifice, side: 693, look: look) {
                    Arrow(from: Square("c4"), to: Square("b5")).fill(Color(0x0E0E11))
                    Arrow(from: Square("b5"), to: Square("e8")).fill(Color(0x0E0E11, 0.8))
                    tag("1", at: "c6", side: 693)
                    tag("2", at: "d7", side: 693)
                    Text("!!").font(tall(40)).foregroundStyle(look.onHot)
                        .frame(width: 40, height: 40).background(look.hot, in: Rectangle())
                        .rotationEffect(.degrees(8))
                        .position(x: Square("b5").centre(693).x + 38, y: Square("b5").centre(693).y - 38)
                }
                Rectangle().fill(look.ink).frame(width: 3)
                VStack(alignment: .leading, spacing: 0) {
                    Text("!!").font(tall(230)).foregroundStyle(look.hot).padding(.top, -38).padding(.bottom, -34)
                    Text("10.Nxb5 was brilliant.").font(tall(50)).lineLimit(1).minimumScaleFactor(0.7)
                    Text("You gave up a knight for two pawns and opened a path to Black's king.").font(.system(size: 18, weight: .medium)).lineSpacing(2).padding(.top, 8)
                    point("1", "If the c6 pawn takes your knight, your bishop takes back with check.").padding(.top, 14)
                    point("2", "A piece that blocks on d7 is then pinned.").padding(.top, 10)
                    Text("About 1 in 9 players at your level find this move.").font(.system(size: 13)).foregroundStyle(look.soft).padding(.top, 12)
                    Spacer(minLength: 8)
                    Graph(line: look.ink, fill: look.ink, axis: look.ink.opacity(0.5)).frame(height: 74)
                    HStack(spacing: 0) {
                        Text("Play it out").font(tall(30)).foregroundStyle(look.onHot).frame(maxWidth: .infinity).frame(height: 58).background(look.hot)
                        Text("Next moment").font(tall(30)).frame(maxWidth: .infinity).frame(height: 58).overlay(Rectangle().strokeBorder(look.ink, lineWidth: 3))
                    }
                    .padding(.top, 14)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 20)
            }
        }
        .foregroundStyle(look.ink)
        .frame(width: 1180, height: 760)
        .background(look.paper)
    }

    private func tag(_ text: String, at square: String, side: CGFloat) -> some View {
        Text(text).font(tall(24)).foregroundStyle(.white)
            .frame(width: 24, height: 28).background(Color(0x0E0E11))
            .position(x: Square(square).centre(side).x - side / 8 * 0.3, y: Square(square).centre(side).y - side / 8 * 0.3)
    }

    private func point(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number).font(tall(22)).foregroundStyle(look.paper).frame(width: 24, height: 28).background(look.ink)
            Text(text).font(.system(size: 16)).lineSpacing(2)
        }
    }
}

private struct BangPhone: View {
    let game: Game
    let look: BangLook
    var yours = true
    /// The turn or an event has just arrived, and the band is full of colour.
    var flood = false
    var line = "Your move."
    var theirs = "Pawn to b5"
    var shout = ""
    var check: Square?
    var over = false

    var body: some View {
        let band = flood ? look.onHot : look.ink
        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .lastTextBaseline) {
                    Text("About 1000").font(tall(34))
                    Spacer()
                    Text("9:21").font(tall(54))
                }
                HStack {
                    Text(theirs).font(.system(size: 15, weight: .medium)).foregroundStyle(look.soft)
                    Spacer()
                    Captured(kinds: [.p, .n], white: true, look: look)
                }
            }
            .foregroundStyle(look.ink)
            .padding(.horizontal, 16)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) { look.hot.frame(height: yours ? 0 : 10) }
            Rectangle().fill(look.ink).frame(height: 3)
            BangBoard(game: game, side: 393, look: look, check: check) { EmptyView() }
            Rectangle().fill(look.ink).frame(height: 3)
            VStack(alignment: .leading, spacing: 0) {
                if over {
                    Text("#").font(tall(104)).padding(.top, -4).padding(.bottom, -22)
                    Text("Mate.").font(tall(104))
                    Spacer(minLength: 0)
                    Actions(titles: ["Review", "Again", "Done"], colour: band)
                } else {
                    Text(line).font(tall(78)).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 14)
                        .foregroundStyle(flood ? look.onHot : (yours ? look.hot : look.ink))
                    HStack(alignment: .lastTextBaseline) {
                        Text("9:13").font(tall(100))
                        Spacer()
                        Captured(kinds: [.p, .b], white: false, look: look)
                    }
                    Spacer(minLength: 0)
                    Actions(titles: ["Take back", "Hint", "More"], colour: band)
                }
            }
            .padding(.horizontal, 16)
            .foregroundStyle(band)
            .frame(height: 280)
            .overlay(alignment: .top) { look.hot.frame(height: yours && !flood && !over ? 10 : 0) }
            .overlay(alignment: .topTrailing) {
                if !shout.isEmpty {
                    Text(shout).font(tall(210)).foregroundStyle(flood ? look.onHot : look.hot).padding(.trailing, 14).padding(.top, -12)
                        .transition(.asymmetric(insertion: .scale(scale: 2.6, anchor: .center).combined(with: .opacity), removal: .opacity))
                }
            }
            .background((flood ? look.hot : look.paper).ignoresSafeArea(edges: .bottom))
        }
        .background(look.paper.ignoresSafeArea())
    }
}

/// The queen is given up, and the rook mates.
private struct BangMoment: View {
    let look: BangLook
    @State private var game = Game("4kb1r/p2B1ppp/4qn2/4p1B1/4P3/1Q6/PPP2PPP/2KR4", last: ("b5", "d7"))
    @State private var yours = false
    @State private var flood = false
    @State private var line = "Their move."
    @State private var theirs = "Thinking"
    @State private var shout = ""
    @State private var check: Square?
    @State private var over = false

    var body: some View {
        BangPhone(game: game, look: look, yours: yours, flood: flood, line: line, theirs: theirs, shout: shout, check: check, over: over)
            .task {
                @MainActor func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
                /// The turn lands, then the screen goes quiet again.
                @MainActor func arrive() async {
                    withAnimation(.snappy(duration: 0.18)) { yours = true; flood = true; line = "Your move." }
                    await wait(0.9)
                    withAnimation(.easeInOut(duration: 0.35)) { flood = false }
                }
                await wait(1.4)
                withAnimation(.easeOut(duration: 0.24)) { game.move("f6", "d7"); theirs = "Knight takes d7" }
                await wait(0.3)
                await arrive()
                await wait(1.6)
                withAnimation(.easeOut(duration: 0.24)) { game.move("b3", "b8") }
                await wait(0.24)
                check = Square("e8")
                withAnimation(.spring(duration: 0.28, bounce: 0.35)) { flood = true; shout = "!!"; line = "Qb8+" }
                await wait(1.5)
                withAnimation(.snappy(duration: 0.25)) { flood = false; shout = ""; yours = false; theirs = "Thinking"; line = "Their move." }
                await wait(0.9)
                withAnimation(.easeOut(duration: 0.24)) { game.move("d7", "b8"); check = nil; theirs = "Knight takes b8" }
                await wait(0.3)
                await arrive()
                await wait(0.9)
                withAnimation(.easeOut(duration: 0.24)) { game.move("d1", "d8") }
                await wait(0.24)
                check = Square("e8")
                withAnimation(.spring(duration: 0.32, bounce: 0.3)) { flood = true; over = true }
                await wait(0.35)
                withAnimation(.spring(duration: 0.5, bounce: 0.3)) { game.topple("e8") }
            }
    }
}
