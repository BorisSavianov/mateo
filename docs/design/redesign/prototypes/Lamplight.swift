// Direction "Lamplight": one lamp over the board, turned to whoever is moving.
import SwiftUI

struct LampLook {
    let room, pool, ink, soft, light, dark, white, whiteShade, black, blackLit, rim, shadow, trace, alarm: Color
    let dim: Double
    init(dark d: Bool) {
        room = Color(d ? 0x0A0908 : 0xD3CCBB)
        pool = Color(d ? 0x42382A : 0xFBF7EA)
        ink = Color(d ? 0xF3ECDD : 0x1B1711)
        soft = Color(d ? 0xB7AB94 : 0x3F382C)
        light = Color(d ? 0x9C8E70 : 0xF4EDDA)
        dark = Color(d ? 0x5C5140 : 0xAD9A73)
        white = Color(d ? 0xFBF5E7 : 0xFFFDF6)
        whiteShade = Color(d ? 0xC9BC9E : 0xD6CAAF)
        black = Color(d ? 0x0E0C0A : 0x221E18)
        blackLit = Color(d ? 0x3C3428 : 0x4E453A)
        rim = Color(d ? 0xCBB98F : 0xF3ECDC)
        shadow = Color(d ? 0x140D04 : 0x3A2404, d ? 0.62 : 0.5)
        trace = Color(d ? 0xF6DA96 : 0x574115, d ? 0.36 : 0.3)
        alarm = Color(d ? 0xC22A1E : 0xA51F15)
        dim = d ? 0.55 : 0.1
    }
}

private func wide(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font { .system(size: size, weight: weight).width(.expanded) }

private func figure(_ kind: Kind) -> Figure {
    let foot = " M22 90 C22 84 27 82 32 81 L33 76 L67 76 L68 81 C73 82 78 84 78 90 Z"
    switch kind {
    case .p: return Figure(body: "M37 77 C45 70 46 63 46 55 L39 55 C39 51 43 49 45 48 C39 45 36 40 36 35 C36 27 42 21 50 21 C58 21 64 27 64 35 C64 40 61 45 55 48 C57 49 61 51 61 55 L54 55 C54 63 55 70 63 77 Z" + foot)
    case .r: return Figure(body: "M33 77 C39 70 40 58 40 46 L32 41 L32 18 L40 18 L40 25 L46 25 L46 18 L54 18 L54 25 L60 25 L60 18 L68 18 L68 41 L60 46 C60 58 61 70 67 77 Z" + foot)
    case .b: return Figure(body: "M35 77 C45 70 46 62 46 55 L38 55 C38 51 42 49 45 48 C39 45 36 40 36 34 C36 25 44 21 47 16 C45 15 44 13 44 11 C44 7 47 5 50 5 C53 5 56 7 56 11 C56 13 55 15 53 16 C56 21 64 25 64 34 C64 40 61 45 55 48 C58 49 62 51 62 55 L54 55 C54 62 55 70 65 77 Z" + foot, cut: "M55 22 L59 26 L50 39 L46 36 Z")
    case .q: return Figure(body: "M34 77 C43 67 45 57 45 49 L37 48 C37 45 40 43 43 43 L27 17 L40 29 L42 10 L50 25 L58 10 L60 29 L73 17 L57 43 C60 43 63 45 63 48 L55 49 C55 57 57 67 66 77 Z" + foot, dots: [(27, 16, 5), (42, 10, 5), (58, 10, 5), (73, 16, 5)])
    case .k: return Figure(body: "M34 77 C43 67 45 57 45 49 L37 48 C37 45 40 43 43 43 C39 39 31 33 33 26 C36 20 43 21 47 24 L47 18 L40 18 L40 11 L47 11 L47 4 L53 4 L53 11 L60 11 L60 18 L53 18 L53 24 C57 21 64 20 67 26 C69 33 61 39 57 43 C60 43 63 45 63 48 L55 49 C55 57 57 67 66 77 Z" + foot)
    case .n: return Figure(body: "M34 78 C33 66 46 61 48.5 48.5 C43 52.5 39 53 36 56.5 C33.5 60 27.5 60.5 25 56.5 C22.8 53 23 49 26 45 C30 38.5 32 33.5 35.5 28.5 C38 25 41 22.5 44.5 21.5 C45 18 45.6 12 46.4 8 C50 12 53 16 55 20 C69.5 25 79 46 70.5 78 Z" + foot, cut: "M38 33 C40 30 44 30 45 33 C43 36 40 36 38 33 Z")
    }
}

/// The piece's shadow on the board, thrown away from the lamp.
private struct CastShadow: Shape {
    let source: Path
    var length: CGFloat
    var lean: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(length, lean) }
        set { length = newValue.first; lean = newValue.second }
    }
    func path(in rect: CGRect) -> Path {
        let thrown = CGAffineTransform(a: 1, b: 0, c: -lean, d: length, tx: lean * 88, ty: 88 * (1 - length))
        return source.applying(thrown.concatenating(CGAffineTransform(scaleX: rect.width / 100, y: rect.height / 100)).concatenating(CGAffineTransform(translationX: rect.minX, y: rect.minY)))
    }
}

private struct LampPiece: View {
    let man: Man
    let look: LampLook
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width / 100
            let shape = Cell(source: figure(man.kind).path)
            ZStack {
                shape.stroke(man.white ? Color(0x1B1711, 0.75) : look.rim.opacity(0.85), style: StrokeStyle(lineWidth: (man.white ? 4 : 4.6) * w, lineJoin: .round))
                shape.fill(LinearGradient(colors: man.white ? [look.white, look.white, look.whiteShade] : [look.blackLit, look.black, look.black], startPoint: .leading, endPoint: .trailing))
                Cell(source: Draw.path(figure(man.kind).cut)).fill(man.white ? Color(0x6B604C) : look.rim)
            }
            .rotationEffect(.degrees(man.fallen ? 90 : 0))
        }
        .padding(0.5)
    }
}

/// The lamp's light on whatever is under it: a clear middle and dusk around.
private struct Beam: View {
    let centre: CGPoint
    let radius: CGFloat
    let dusk: Double
    var body: some View {
        RadialGradient(stops: [.init(color: .clear, location: 0), .init(color: .clear, location: 0.3), .init(color: .black.opacity(dusk), location: 1)],
                       center: .center, startRadius: 0, endRadius: radius)
            .frame(width: 2400, height: 2400)
            .position(centre)
            .allowsHitTesting(false)
    }
}

private struct LampBoard<Extra: View>: View {
    let game: Game
    let side: CGFloat
    let look: LampLook
    /// Positive throws the shadows away from your side, negative towards it.
    var throwTo: CGFloat = 0.72
    var lamp: CGPoint
    var radius: CGFloat
    var dusk: Double
    var check: Square?
    @ViewBuilder var extra: () -> Extra

    var body: some View {
        Board(game: game, side: side, light: look.light, dark: look.dark, coordinates: look.ink) {
            ForEach([game.from, game.to].compactMap { $0 }, id: \.self) { square in
                Tint(square: square, side: side, colour: look.trace)
            }
            if let check { Tint(square: check, side: side, colour: look.alarm) }
            Beam(centre: lamp, radius: radius, dusk: dusk).frame(width: side, height: side).clipped()
            ForEach(game.men) { man in
                CastShadow(source: figure(man.kind).path, length: man.fallen ? 0.1 : throwTo, lean: man.fallen ? 0 : 0.46)
                    .fill(look.shadow)
                    .blur(radius: side / 560)
                    .frame(width: side / 8, height: side / 8)
                    .position(man.at.centre(side))
            }
            .frame(width: side, height: side)
            .clipped()
        } piece: { man in
            LampPiece(man: man, look: look)
        } over: {
            extra()
        }
        .clipped()
    }
}

/// The room, lit where the lamp points.
private struct Room: View {
    let look: LampLook
    let centre: UnitPoint
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                look.room
                RadialGradient(colors: [look.pool, look.pool.opacity(0)], center: .center, startRadius: 0, endRadius: max(proxy.size.width, proxy.size.height) * 0.62)
                    .frame(width: proxy.size.width * 2.4, height: proxy.size.height * 2.4)
                    .position(x: proxy.size.width * centre.x, y: proxy.size.height * centre.y)
            }
        }
        .ignoresSafeArea()
    }
}

private struct Captured: View {
    let kinds: [Kind]
    let white: Bool
    let look: LampLook
    var body: some View {
        HStack(spacing: -7) {
            ForEach(Array(kinds.enumerated()), id: \.offset) { index, kind in
                LampPiece(man: Man(id: index, kind: kind, white: white, at: Square(f: 0, r: 0)), look: look).frame(width: 26, height: 26)
            }
        }
    }
}

struct Lamplight: View {
    let screen: String
    @Environment(\.colorScheme) private var scheme
    private var look: LampLook { LampLook(dark: scheme == .dark) }

    var body: some View {
        switch screen {
        case "play": play
        case "macgame": macGame
        case "review": review
        case "moment": LampMoment(look: look)
        default: LampPhone(game: .middle, look: look, yours: true, line: "Your move", theirs: "Pawn to b5")
        }
    }

    private var play: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Mateo").font(wide(17, .bold))
                Spacer()
                Image(systemName: "gearshape").font(.system(size: 20))
            }
            .padding(.horizontal, 22)
            .frame(height: 44)
            Text("Your move.").font(wide(38, .bold)).padding(.top, 18)
            Text("9:13 left against About 1000").font(.system(size: 16)).foregroundStyle(look.soft).padding(.top, 6)
            LampBoard(game: .middle, side: 352, look: look, lamp: CGPoint(x: 176, y: 300), radius: 390, dusk: look.dim) { EmptyView() }
                .shadow(color: .black.opacity(0.45), radius: 24, y: 16)
                .padding(.top, 24)
            Text("Continue").font(wide(19, .bold)).foregroundStyle(look.room)
                .frame(maxWidth: .infinity).frame(height: 56).background(look.ink, in: RoundedRectangle(cornerRadius: 3))
                .padding(.horizontal, 21).padding(.top, 24)
            HStack {
                ForEach(["New game", "Chess clock", "Your Mac"], id: \.self) { title in
                    Text(title).font(wide(14)).frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 24)
            Spacer(minLength: 0)
            HStack {
                ForEach(["Play", "Puzzles", "Games", "Progress"], id: \.self) { tab in
                    VStack(spacing: 6) {
                        Text(tab).font(wide(12, tab == "Play" ? .bold : .regular)).foregroundStyle(tab == "Play" ? look.ink : look.soft)
                        Ellipse().fill(tab == "Play" ? look.ink : .clear).frame(width: 22, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 8)
        }
        .foregroundStyle(look.ink)
        .background(Room(look: look, centre: UnitPoint(x: 0.5, y: 0.5)))
    }

    private var macGame: some View {
        HStack(spacing: 48) {
            LampBoard(game: .middle, side: 680, look: look, lamp: CGPoint(x: 340, y: 560), radius: 760, dusk: look.dim) { EmptyView() }
                .shadow(color: .black.opacity(0.5), radius: 36, y: 22)
            VStack(alignment: .leading, spacing: 0) {
                Text("About 1000").font(wide(22)).foregroundStyle(look.soft)
                HStack(spacing: 12) {
                    Text("9:21").font(wide(40, .light)).foregroundStyle(look.soft)
                    Captured(kinds: [.p, .n], white: true, look: look)
                }
                Text("Philidor Defense").font(.system(size: 13)).foregroundStyle(look.soft).padding(.top, 36)
                VStack(spacing: 0) {
                    ForEach(Array([("6", "Bc4", "Nf6"), ("7", "Qb3", "Qe7"), ("8", "Nc3", "c6"), ("9", "Bg5", "b5")].enumerated()), id: \.offset) { index, row in
                        HStack {
                            Text(row.0).foregroundStyle(look.soft).frame(width: 30, alignment: .leading)
                            Text(row.1).frame(width: 90, alignment: .leading)
                            Text(row.2).padding(.horizontal, 6).padding(.vertical, 2).background(index == 3 ? look.trace : .clear)
                            Spacer()
                        }
                        .font(wide(16, .regular))
                        .frame(height: 30)
                    }
                }
                .padding(.top, 8)
                Text("Type a move, such as Nxb5, and press Return").font(.system(size: 12)).foregroundStyle(look.soft).padding(.top, 8)
                Spacer()
                Text("Your move").font(wide(38, .bold))
                Text("9:13").font(wide(88, .light))
                Captured(kinds: [.p, .b], white: false, look: look)
                HStack(spacing: 26) {
                    Label("Take back", systemImage: "arrow.uturn.backward")
                    Label("Hint", systemImage: "lightbulb")
                    Label("More", systemImage: "ellipsis")
                }
                .font(wide(14))
                .padding(.top, 26)
            }
            .padding(.vertical, 56)
            .frame(width: 340)
        }
        .foregroundStyle(look.ink)
        .frame(width: 1180, height: 760)
        .background(Room(look: look, centre: UnitPoint(x: 0.34, y: 0.82)))
    }

    private var review: some View {
        let spot = Square("b5").centre(640)
        return VStack(spacing: 0) {
            HStack {
                Text("‹ Games").font(.system(size: 14)).foregroundStyle(look.soft)
                Text("You won in 17 moves").font(wide(17, .bold)).padding(.leading, 12)
                Spacer()
                HStack(spacing: 26) {
                    ForEach(["Summary", "Key moments", "All moves"], id: \.self) { tab in
                        VStack(spacing: 5) {
                            Text(tab).font(wide(13, tab == "Key moments" ? .bold : .regular)).foregroundStyle(tab == "Key moments" ? look.ink : look.soft)
                            Ellipse().fill(tab == "Key moments" ? look.ink : .clear).frame(width: 26, height: 4)
                        }
                    }
                }
            }
            .padding(.horizontal, 36)
            .frame(height: 68)
            HStack(alignment: .top, spacing: 44) {
                LampBoard(game: .sacrifice, side: 648, look: look, lamp: spot, radius: 370, dusk: scheme == .dark ? 0.52 : 0.24) {
                    Arrow(from: Square("c4"), to: Square("b5")).fill(look.ink.opacity(0.9))
                    Arrow(from: Square("b5"), to: Square("e8")).fill(look.ink.opacity(0.6))
                    tag("1", at: "c6", side: 648)
                    tag("2", at: "d7", side: 648)
                    Text("!!").font(wide(19, .black)).foregroundStyle(look.room)
                        .frame(width: 36, height: 36).background(look.ink, in: Circle())
                        .position(x: spot.x + 34, y: spot.y - 34)
                }
                .shadow(color: .black.opacity(0.5), radius: 36, y: 22)
                VStack(alignment: .leading, spacing: 0) {
                    Text("10.Nxb5").font(wide(46, .bold))
                    Text("Brilliant.").font(wide(46, .light))
                    Text("You gave up a knight for two pawns and opened a path to Black's king.").font(.system(size: 17)).lineSpacing(4).padding(.top, 16)
                    point("1", "If the c6 pawn takes your knight, your bishop takes back with check.").padding(.top, 18)
                    point("2", "A piece that blocks on d7 is then pinned.").padding(.top, 10)
                    Text("About 1 in 9 players at your level find this move.").font(.system(size: 13)).foregroundStyle(look.soft).padding(.top, 14)
                    Spacer(minLength: 8)
                    Graph(line: look.ink, fill: look.ink.opacity(0.14), axis: look.ink.opacity(0.3)).frame(height: 92)
                    HStack(spacing: 22) {
                        Text("Play it out").font(wide(15, .bold)).foregroundStyle(look.room)
                            .padding(.horizontal, 24).frame(height: 46).background(look.ink, in: RoundedRectangle(cornerRadius: 3))
                        Text("Next moment").font(wide(15, .bold))
                    }
                    .padding(.top, 18)
                }
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 36)
        }
        .foregroundStyle(look.ink)
        .frame(width: 1180, height: 760)
        .background(Room(look: look, centre: UnitPoint(x: 0.25, y: 0.45)))
    }

    private func tag(_ text: String, at square: String, side: CGFloat) -> some View {
        Text(text).font(wide(14, .bold)).foregroundStyle(look.room)
            .frame(width: 24, height: 24).background(look.ink, in: Circle())
            .position(x: Square(square).centre(side).x - side / 8 * 0.3, y: Square(square).centre(side).y - side / 8 * 0.3)
    }

    private func point(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number).font(wide(13, .bold)).foregroundStyle(look.room).frame(width: 24, height: 24).background(look.ink, in: Circle())
            Text(text).font(.system(size: 15)).lineSpacing(3)
        }
    }
}

private struct LampPhone: View {
    let game: Game
    let look: LampLook
    var yours: Bool
    var line: String
    var theirs: String
    var check: Square?

    private var lamp: CGPoint { check?.centre(393) ?? CGPoint(x: 196, y: yours ? 320 : 73) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("About 1000").font(wide(20))
                    Text("\(theirs), Philidor Defense").font(.system(size: 14))
                }
                Spacer()
                Captured(kinds: [.p, .n], white: true, look: look)
                Text("9:21").font(wide(30, .light))
            }
            .foregroundStyle(yours ? look.soft : look.ink)
            .padding(.horizontal, 18)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 14)
            LampBoard(game: game, side: 393, look: look, throwTo: yours ? 0.72 : -0.42, lamp: lamp,
                      radius: check == nil ? 430 : 150, dusk: check == nil ? look.dim : min(look.dim + 0.3, 0.75), check: check) { EmptyView() }
                .shadow(color: .black.opacity(0.4), radius: 20, y: 10)
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(line).font(wide(32, .bold)).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer()
                    Captured(kinds: [.p, .b], white: false, look: look)
                }
                .padding(.top, 18)
                HStack {
                    Text("9:13").font(wide(72, .light))
                    Spacer()
                }
                Spacer(minLength: 0)
                HStack {
                    ForEach([("Take back", "arrow.uturn.backward"), ("Hint", "lightbulb"), ("More", "ellipsis")], id: \.0) { title, symbol in
                        VStack(spacing: 7) {
                            Image(systemName: symbol).font(.system(size: 22)).frame(height: 24)
                            Text(title).font(wide(13))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                    }
                }
                .padding(.bottom, 8)
            }
            .foregroundStyle(yours ? look.ink : look.soft)
            .padding(.horizontal, 18)
            .frame(height: 230)
        }
        .foregroundStyle(look.ink)
        .background(Room(look: look, centre: UnitPoint(x: 0.5, y: yours ? 0.72 : 0.16)))
    }
}

/// The lamp swings to you, then narrows on their king when you give check.
private struct LampMoment: View {
    let look: LampLook
    @State private var game = Game("rn2kb1r/p3qppp/2p2n2/1N2p1B1/2B1P3/1Q6/PPP2PPP/R3K2R", last: ("c3", "b5"))
    @State private var yours = false
    @State private var line = "Their move"
    @State private var theirs = "Thinking"
    @State private var check: Square?

    var body: some View {
        LampPhone(game: game, look: look, yours: yours, line: line, theirs: theirs, check: check)
            .task {
                try? await Task.sleep(for: .seconds(1.8))
                withAnimation(.easeInOut(duration: 0.28)) { game.move("c6", "b5"); theirs = "Pawn takes b5" }
                try? await Task.sleep(for: .seconds(0.3))
                withAnimation(.spring(duration: 0.7, bounce: 0.12)) { yours = true; line = "Your move" }
                try? await Task.sleep(for: .seconds(2.2))
                withAnimation(.easeInOut(duration: 0.24)) { game.move("c4", "b5") }
                try? await Task.sleep(for: .seconds(0.22))
                withAnimation(.spring(duration: 0.45, bounce: 0)) { check = Square("e8"); line = "Check."; yours = true }
                try? await Task.sleep(for: .seconds(2.4))
                withAnimation(.easeInOut(duration: 0.28)) { game.move("b8", "d7"); theirs = "Knight to d7" }
                withAnimation(.spring(duration: 0.6, bounce: 0)) { check = nil; line = "Your move" }
            }
    }
}
