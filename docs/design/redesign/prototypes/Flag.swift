// Direction "Flag": the app is a chess clock turned towards your seat.
import SwiftUI

struct FlagLook {
    let body, dial, mark, ink, soft, onCase, onCaseSoft, needle, flag, light, dark, white, whiteLine, black, blackLine, key, keyInk, keyEdge, enamel, enamelEdge, chrome: Color
    init(dark d: Bool) {
        body = Color(d ? 0x08090A : 0xDAD8D0)
        dial = Color(d ? 0x0C0D0E : 0xFBFAF4)
        mark = Color(d ? 0xFFB055 : 0x141618)
        ink = Color(d ? 0xF1ECE0 : 0x141618)
        soft = Color(d ? 0xA9A498 : 0x45474B)
        enamel = Color(d ? 0x10302E : 0x17514C)
        enamelEdge = Color(d ? 0x05100F : 0x0B2C29)
        onCase = Color(d ? 0xF1ECE0 : 0xFBFAF4)
        onCaseSoft = Color(d ? 0x9FBDB7 : 0xBFD8D2)
        chrome = Color(d ? 0x8B9391 : 0xE8E6DF)
        needle = Color(d ? 0xFF7A1A : 0xD6480A)
        flag = Color(d ? 0xFF453A : 0xC1121F)
        light = Color(d ? 0x8A9B96 : 0xF1EFE7)
        dark = Color(d ? 0x45605B : 0x84A39B)
        white = Color(d ? 0xF6F3EA : 0xFFFFFF)
        whiteLine = Color(d ? 0x0B0C0D : 0x141618)
        black = Color(d ? 0x0F1011 : 0x1A1C1E)
        blackLine = Color(d ? 0xD8D3C6 : 0xF2F1EC)
        key = Color(d ? 0x1B1D20 : 0xFBFAF4)
        keyInk = Color(d ? 0xF1ECE0 : 0x141618)
        keyEdge = Color(d ? 0x000000 : 0x0B2C29)
    }
}

private func din(_ size: CGFloat) -> Font { .custom("DINAlternate-Bold", fixedSize: size) }
private func condensed(_ size: CGFloat) -> Font { .custom("DINCondensed-Bold", fixedSize: size) }

private func figure(_ kind: Kind) -> Figure {
    let foot = " M24 90 L76 90 L76 83 L69 76 L31 76 L24 83 Z"
    switch kind {
    case .p: return Figure(body: "M37 77 L43 55 L57 55 L63 77 Z M44 30 L56 30 L64 38 L64 48 L56 56 L44 56 L36 48 L36 38 Z" + foot)
    case .r: return Figure(body: "M33 77 L37 45 L29 45 L29 19 L39 19 L39 27 L45 27 L45 19 L55 19 L55 27 L61 27 L61 19 L71 19 L71 45 L63 45 L67 77 Z" + foot)
    case .b: return Figure(body: "M38 77 L44 58 L35 47 L50 15 L65 47 L56 58 L62 77 Z" + foot, cut: "M54 25 L59 30 L46 47 L42 43 Z", dots: [(50, 10, 6)])
    case .q: return Figure(body: "M35 77 L41 52 L20 24 L37 39 L40 15 L50 36 L60 15 L63 39 L80 24 L59 52 L65 77 Z" + foot, dots: [(20, 22, 6), (40, 12, 6), (60, 12, 6), (80, 22, 6)])
    case .k: return Figure(body: "M34 77 L40 53 L28 42 L37 30 L63 30 L72 42 L60 53 L66 77 Z M45 3 L55 3 L55 11 L64 11 L64 21 L55 21 L55 31 L45 31 L45 21 L36 21 L36 11 L45 11 Z" + foot)
    case .n: return Figure(body: "M31 77 L37 62 L49 49 L38 54 L29 59 L20 52 L22 44 L35 25 L43 20 L46 7 L56 19 L69 27 L76 45 L71 77 Z" + foot, cut: "M39 30 L45 34 L39 39 L34 34 Z M60 26 L66 30 L70 44 L67 62 L64 44 Z")
    }
}

private struct FlagPiece: View {
    let man: Man
    let look: FlagLook
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width / 100
            let shape = Cell(source: figure(man.kind).path)
            ZStack {
                Ellipse().fill(.black.opacity(0.22)).frame(width: 66 * w, height: 12 * w).position(x: 53 * w, y: 90 * w)
                shape.stroke(man.white ? look.whiteLine : look.blackLine, style: StrokeStyle(lineWidth: (man.white ? 6 : 4.5) * w, lineJoin: .miter, miterLimit: 2))
                shape.fill(man.white ? look.white : look.black)
                Cell(source: Draw.path(figure(man.kind).cut)).fill(man.white ? look.whiteLine : look.blackLine)
            }
            .rotationEffect(.degrees(man.fallen ? 90 : 0))
        }
        .padding(1)
    }
}

/// A chess clock face. The hand comes to twelve as the time runs out, and lifts the flag.
private struct Dial: View, Animatable {
    var remaining: Double
    var lift: Double
    let look: FlagLook
    var numerals = true
    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(remaining, lift) }
        set { remaining = newValue.first; lift = newValue.second }
    }

    var body: some View {
        Canvas { context, size in
            let r = size.width / 2, c = CGPoint(x: r, y: r)
            func at(_ degrees: Double, _ out: CGFloat) -> CGPoint {
                let a = degrees * .pi / 180
                return CGPoint(x: c.x + CGFloat(sin(a)) * out, y: c.y - CGFloat(cos(a)) * out)
            }
            func disc(_ radius: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: 2 * radius, height: 2 * radius)) }
            context.fill(disc(r), with: .color(look.enamelEdge))
            context.fill(disc(r * 0.96), with: .color(look.chrome))
            context.fill(disc(r * 0.9), with: .color(look.dial))
            for i in 0..<60 where numerals || i % 5 == 0 {
                let long = i % 5 == 0
                context.stroke(Path { $0.move(to: at(Double(i) * 6, r * (long ? 0.72 : 0.81))); $0.addLine(to: at(Double(i) * 6, r * 0.86)) },
                               with: .color(look.mark), lineWidth: long ? max(r * 0.04, 1.5) : 1)
            }
            if numerals {
                for (hour, degrees) in [("3", 90.0), ("6", 180), ("9", 270)] {
                    context.draw(Text(hour).font(condensed(r * 0.28)).foregroundStyle(look.mark), at: at(degrees, r * 0.55))
                }
            }
            // The last five minutes are marked on the dial.
            context.stroke(Path { $0.addArc(center: c, radius: r * 0.865, startAngle: .degrees(-120), endAngle: .degrees(-90), clockwise: false) }, with: .color(look.flag), lineWidth: r * 0.07)
            let minute = (3600 - remaining) / 10
            context.stroke(Path { $0.move(to: at(minute + 180, r * 0.14)); $0.addLine(to: at(minute, r * 0.78)) }, with: .color(look.needle), style: StrokeStyle(lineWidth: max(r * 0.07, 2), lineCap: .butt))
            let second = remaining.truncatingRemainder(dividingBy: 60) * -6
            context.stroke(Path { $0.move(to: c); $0.addLine(to: at(second, r * 0.7)) }, with: .color(look.mark.opacity(0.6)), lineWidth: 1.2)
            context.fill(disc(r * 0.08), with: .color(look.mark))
            // The flag hangs by twelve and is pushed aside as the hand arrives.
            let pivot = CGPoint(x: c.x + r * 0.04, y: c.y - r * 0.89)
            let angle = lift * 84 * .pi / 180
            let tip = CGPoint(x: pivot.x + CGFloat(sin(angle)) * r * 0.66, y: pivot.y + CGFloat(cos(angle)) * r * 0.66)
            let across = CGPoint(x: CGFloat(cos(angle)) * r * 0.19, y: -CGFloat(sin(angle)) * r * 0.19)
            context.fill(Path { $0.move(to: CGPoint(x: pivot.x - across.x, y: pivot.y - across.y)); $0.addLine(to: CGPoint(x: pivot.x + across.x, y: pivot.y + across.y)); $0.addLine(to: tip); $0.closeSubpath() }, with: .color(look.flag))
            context.fill(Path(ellipseIn: CGRect(x: pivot.x - 3, y: pivot.y - 3, width: 6, height: 6)), with: .color(look.mark))
        }
    }
}

private struct Key: View {
    let title: String
    let symbol: String
    let look: FlagLook
    var primary = false
    var height: CGFloat = 56
    var body: some View {
        HStack(spacing: 8) {
            if !symbol.isEmpty { Image(systemName: symbol).font(.system(size: 16, weight: .bold)) }
            Text(title).font(din(height > 50 ? 19 : 16))
        }
        .foregroundStyle(primary ? Color.white : look.keyInk)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(primary ? look.needle : look.key, in: RoundedRectangle(cornerRadius: 5))
        .background(RoundedRectangle(cornerRadius: 5).fill(look.keyEdge).offset(y: 4))
    }
}

/// The two buttons on top of the clock: yours stands up while it's your turn.
private struct Plungers: View {
    let look: FlagLook
    let yours: Bool
    var body: some View {
        HStack {
            plunger(up: !yours)
            Spacer()
            plunger(up: yours)
        }
        .padding(.horizontal, 34)
        .frame(height: 24, alignment: .bottom)
    }
    private func plunger(up: Bool) -> some View {
        VStack(spacing: 0) {
            UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10)
                .fill(LinearGradient(colors: [look.chrome, Color(0x9C9E99), look.chrome, Color(0x767974)], startPoint: .leading, endPoint: .trailing))
                .frame(width: 92, height: up ? 19 : 7)
            Rectangle().fill(look.enamelEdge).frame(width: 112, height: 5)
        }
    }
}

private struct Captured: View {
    let kinds: [Kind]
    let white: Bool
    let look: FlagLook
    var body: some View {
        HStack(spacing: -6) {
            ForEach(Array(kinds.enumerated()), id: \.offset) { index, kind in
                FlagPiece(man: Man(id: index, kind: kind, white: white, at: Square(f: 0, r: 0)), look: look).frame(width: 26, height: 26)
            }
        }
    }
}

private struct FlagBoard<Extra: View>: View {
    let game: Game
    let side: CGFloat
    let look: FlagLook
    @ViewBuilder var extra: () -> Extra
    var body: some View {
        Board(game: game, side: side, light: look.light, dark: look.dark, coordinates: .black) {
            ForEach([game.from, game.to].compactMap { $0 }, id: \.self) { square in
                Tint(square: square, side: side, colour: look.needle.opacity(0.42))
            }
        } piece: { man in
            FlagPiece(man: man, look: look)
        } over: {
            extra()
        }
    }
}

struct Flag: View {
    let screen: String
    @Environment(\.colorScheme) private var scheme
    private var look: FlagLook { FlagLook(dark: scheme == .dark) }

    var body: some View {
        switch screen {
        case "play": play
        case "macgame": macGame
        case "review": review
        case "moment": FlagMoment(look: look)
        default: FlagPhone(game: .middle, look: look, remaining: 553, lift: 0, line: "Your move", theirs: "Pawn to b5")
        }
    }

    private var play: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Mateo").font(condensed(48)).foregroundStyle(look.ink)
                Spacer()
                Image(systemName: "gearshape.fill").font(.system(size: 20)).foregroundStyle(look.ink)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            FlagBoard(game: .middle, side: 326, look: look) { EmptyView() }
                .padding(6)
                .background(look.ink)
            Spacer(minLength: 12)
            Plungers(look: look, yours: true)
            VStack(spacing: 0) {
                HStack(spacing: 18) {
                    Dial(remaining: 553, lift: 0, look: look).frame(width: 128, height: 128)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Your move").font(condensed(40))
                        Text("9:13 left against\nAbout 1000").font(.system(size: 15)).foregroundStyle(look.onCaseSoft).fixedSize()
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                Key(title: "Continue", symbol: "", look: look, primary: true, height: 56).padding(.horizontal, 20).padding(.top, 14)
                HStack(spacing: 10) {
                    Key(title: "New game", symbol: "plus", look: look, height: 48)
                    Key(title: "Clock", symbol: "timer", look: look, height: 48)
                    Key(title: "Your Mac", symbol: "laptopcomputer", look: look, height: 48)
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                HStack {
                    ForEach(["Play", "Puzzles", "Games", "Progress"], id: \.self) { tab in
                        VStack(spacing: 6) {
                            Rectangle().fill(tab == "Play" ? look.needle : .clear).frame(width: 34, height: 4)
                            Text(tab).font(din(16)).foregroundStyle(tab == "Play" ? look.onCase : look.onCaseSoft)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 14)
                .padding(.bottom, 6)
            }
            .foregroundStyle(look.onCase)
            .background(look.enamel.ignoresSafeArea(edges: .bottom))
        }
        .background(look.body.ignoresSafeArea())
    }

    private var macGame: some View {
        HStack(spacing: 32) {
            FlagBoard(game: .middle, side: 672, look: look) { EmptyView() }
                .padding(8)
                .background(look.ink)
            VStack(alignment: .leading, spacing: 0) {
                Text("Philidor Defense").font(.system(size: 13)).foregroundStyle(look.onCaseSoft)
                HStack(spacing: 14) {
                    Dial(remaining: 561, lift: 0, look: look, numerals: false).frame(width: 84, height: 84)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("About 1000").font(din(22))
                        Captured(kinds: [.p, .n], white: true, look: look)
                    }
                    Spacer()
                    Text("9:21").font(din(44)).foregroundStyle(look.onCaseSoft)
                }
                .padding(.top, 10)
                VStack(spacing: 0) {
                    ForEach(Array([("6", "Bc4", "Nf6"), ("7", "Qb3", "Qe7"), ("8", "Nc3", "c6"), ("9", "Bg5", "b5")].enumerated()), id: \.offset) { index, row in
                        HStack {
                            Text(row.0).foregroundStyle(look.soft).frame(width: 34, alignment: .leading)
                            Text(row.1).frame(width: 90, alignment: .leading)
                            Text(row.2).padding(.horizontal, 8).padding(.vertical, 1)
                                .background(index == 3 ? look.needle.opacity(0.35) : .clear)
                            Spacer()
                        }
                        .font(din(19))
                        .frame(height: 30)
                    }
                }
                .foregroundStyle(look.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(look.key)
                .padding(.top, 18)
                Text("Type a move, such as Nxb5, and press Return").font(.system(size: 12)).foregroundStyle(look.onCaseSoft).padding(.top, 8)
                Spacer()
                Text("Your move").font(condensed(46))
                HStack(alignment: .center, spacing: 18) {
                    Dial(remaining: 553, lift: 0, look: look).frame(width: 220, height: 220)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("9:13").font(din(68))
                        Captured(kinds: [.p, .b], white: false, look: look)
                    }
                }
                HStack(spacing: 10) {
                    Key(title: "Take back", symbol: "arrow.uturn.backward", look: look, height: 44)
                    Key(title: "Hint", symbol: "lightbulb", look: look, height: 44)
                    Key(title: "More", symbol: "ellipsis", look: look, height: 44)
                }
                .padding(.top, 20)
            }
            .foregroundStyle(look.onCase)
            .padding(.horizontal, 26)
            .padding(.vertical, 30)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(look.enamel)
        }
        .padding(.leading, 28)
        .frame(width: 1180, height: 760)
        .background(look.body)
    }

    private var review: some View {
        VStack(spacing: 0) {
            HStack {
                Text("‹ Games").font(din(17)).foregroundStyle(look.soft)
                Text("You won in 17 moves").font(condensed(28)).padding(.leading, 12).padding(.top, 4)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(["Summary", "Key moments", "All moves"], id: \.self) { tab in
                        Text(tab).font(din(15))
                            .foregroundStyle(tab == "Key moments" ? look.dial : look.ink)
                            .padding(.horizontal, 16).frame(height: 34)
                            .background(tab == "Key moments" ? look.ink : look.key, in: RoundedRectangle(cornerRadius: 4))
                    }
                }
            }
            .foregroundStyle(look.ink)
            .padding(.horizontal, 28)
            .frame(height: 68)
            HStack(alignment: .top, spacing: 32) {
                FlagBoard(game: .sacrifice, side: 640, look: look) {
                    Arrow(from: Square("c4"), to: Square("b5")).fill(look.needle)
                    Arrow(from: Square("b5"), to: Square("e8")).fill(look.needle.opacity(0.75))
                    tag("1", at: "c6", side: 640)
                    tag("2", at: "d7", side: 640)
                    Text("!!").font(condensed(28)).foregroundStyle(.white).padding(.top, 6)
                        .frame(width: 34, height: 34).background(look.needle, in: Circle())
                        .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                        .position(x: Square("b5").centre(640).x + 34, y: Square("b5").centre(640).y - 34)
                }
                .padding(8)
                .background(look.ink)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text("10.Nxb5").font(condensed(80))
                        Text("!! Brilliant").font(din(20)).foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 6).background(look.needle)
                    }
                    Text("You gave up a knight for two pawns and opened a path to Black's king.").font(.system(size: 18)).lineSpacing(3)
                    point("1", "If the c6 pawn takes your knight, your bishop takes back with check.").padding(.top, 16)
                    point("2", "A piece that blocks on d7 is then pinned.").padding(.top, 10)
                    Text("About 1 in 9 players at your level find this move.").font(.system(size: 14)).foregroundStyle(look.onCaseSoft).padding(.top, 14)
                    Spacer(minLength: 8)
                    HStack(spacing: 18) {
                        Gauge(value: 3.5, look: look).frame(width: 132, height: 84).background(look.dial)
                        Graph(line: look.needle, fill: look.needle.opacity(0.18), axis: look.ink.opacity(0.35))
                            .frame(height: 84).background(look.dial)
                    }
                    HStack(spacing: 10) {
                        Key(title: "Play it out", symbol: "play.fill", look: look, primary: true, height: 46)
                        Key(title: "Next moment", symbol: "forward.end.fill", look: look, height: 46)
                    }
                    .padding(.top, 16)
                }
                .foregroundStyle(look.onCase)
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 24)
                .frame(maxHeight: .infinity)
                .background(look.enamel)
            }
            .padding(.leading, 28)
        }
        .frame(width: 1180, height: 760)
        .background(look.body)
    }

    private func tag(_ text: String, at square: String, side: CGFloat) -> some View {
        Text(text).font(din(18)).foregroundStyle(look.ink)
            .frame(width: 24, height: 26).background(look.dial).overlay(Rectangle().strokeBorder(look.ink, lineWidth: 1.5))
            .position(x: Square(square).centre(side).x - side / 8 * 0.3, y: Square(square).centre(side).y - side / 8 * 0.3)
    }

    private func point(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number).font(din(17)).frame(width: 24, height: 26).overlay(Rectangle().strokeBorder(look.onCase, lineWidth: 1.5))
            Text(text).font(.system(size: 16)).lineSpacing(2)
        }
    }
}

/// The advantage as a needle: Black to the left, White to the right.
private struct Gauge: View {
    let value: Double
    let look: FlagLook
    var body: some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height - 20), r = size.height - 24
            func at(_ degrees: Double, _ out: CGFloat) -> CGPoint {
                CGPoint(x: c.x + CGFloat(sin(degrees * .pi / 180)) * out, y: c.y - CGFloat(cos(degrees * .pi / 180)) * out)
            }
            for i in -8...8 {
                context.stroke(Path { $0.move(to: at(Double(i) * 10, r * (i % 4 == 0 ? 0.76 : 0.86))); $0.addLine(to: at(Double(i) * 10, r)) }, with: .color(look.mark), lineWidth: i % 4 == 0 ? 2 : 1)
            }
            context.stroke(Path { $0.move(to: c); $0.addLine(to: at(min(max(value, -8), 8) * 10, r * 0.95)) }, with: .color(look.needle), lineWidth: 3)
            context.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(look.mark))
            context.draw(Text("+3.5 White").font(din(14)).foregroundStyle(look.mark), at: CGPoint(x: c.x, y: size.height - 6))
        }
    }
}

/// The phone's game screen, also the stage for the moment.
private struct FlagPhone: View {
    let game: Game
    let look: FlagLook
    var remaining: Double
    var lift: Double
    var line: String
    var theirs: String
    var theirTurn = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Dial(remaining: 561, lift: 0, look: look, numerals: false).frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 1) {
                    Text("About 1000").font(din(21))
                    Text(theirs).font(.system(size: 14)).foregroundStyle(look.soft)
                }
                Spacer()
                Captured(kinds: [.p, .n], white: true, look: look)
                Text("9:21").font(din(34)).foregroundStyle(theirTurn ? look.ink : look.soft)
            }
            .padding(.horizontal, 16)
            .frame(height: 82)
            FlagBoard(game: game, side: 393, look: look) { EmptyView() }
            Spacer(minLength: 0)
            Plungers(look: look, yours: !theirTurn)
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    Dial(remaining: remaining, lift: lift, look: look).frame(width: 164, height: 164)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(line).font(condensed(36)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(String(format: "%d:%02d", Int(remaining.rounded(.up)) / 60, Int(remaining.rounded(.up)) % 60))
                            .font(din(64)).foregroundStyle(remaining <= 10 ? Color(0xFF9A8F) : look.onCase).contentTransition(.numericText())
                        Captured(kinds: [.p, .b], white: false, look: look)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                Spacer(minLength: 8)
                HStack(spacing: 10) {
                    Key(title: "Take back", symbol: "arrow.uturn.backward", look: look, height: 52)
                    Key(title: "Hint", symbol: "lightbulb", look: look, height: 52)
                    Key(title: "More", symbol: "ellipsis", look: look, height: 52)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .foregroundStyle(look.onCase)
            .frame(height: 248)
            .background(look.enamel.ignoresSafeArea(edges: .bottom))
        }
        .foregroundStyle(look.ink)
        .background(look.body.ignoresSafeArea())
    }
}

/// Their move arrives, your time runs out, and the flag falls.
private struct FlagMoment: View {
    let look: FlagLook
    @State private var game = Game("rn2kb1r/pp2qppp/2p2n2/4p1B1/2B1P3/1QN5/PPP2PPP/R3K2R")
    @State private var remaining = 553.0
    @State private var lift = 0.0
    @State private var line = "Their move"
    @State private var theirTurn = true

    var body: some View {
        FlagPhone(game: game, look: look, remaining: remaining, lift: lift, line: line, theirs: theirTurn ? "Thinking" : "Pawn to b5", theirTurn: theirTurn)
            .task {
                try? await Task.sleep(for: .seconds(1.6))
                withAnimation(.easeOut(duration: 0.24)) { game.move("b7", "b5") }
                try? await Task.sleep(for: .seconds(0.3))
                withAnimation(.snappy(duration: 0.18)) { theirTurn = false; line = "Your move" }
                try? await Task.sleep(for: .seconds(1.6))
                withAnimation(.easeInOut(duration: 1.6)) { remaining = 30; lift = 0.82 }
                try? await Task.sleep(for: .seconds(1.8))
                for second in stride(from: 9, through: 1, by: -1) {
                    withAnimation(.linear(duration: 0.12)) { remaining = Double(second); lift = 1 - Double(second) / 60 }
                    try? await Task.sleep(for: .seconds(0.3))
                }
                withAnimation(.linear(duration: 0.08)) { remaining = 0; lift = 1 }
                try? await Task.sleep(for: .seconds(0.5))
                withAnimation(.spring(duration: 0.55, bounce: 0.55)) { lift = 0 }
                line = "Flag down"
                game.topple("e1")
            }
    }
}
