import AVFoundation

public enum BoardSound: String, CaseIterable, Sendable {
    case setDown = "set-down", capture, check, gameOver = "game-over", solved, wrong, tick
    /// A strong move or a blunder shown in a review.
    case stamp
    /// A brilliant one.
    case brilliant

    /// What is heard at each of the board's moments. Picking up and dragging are silent, and a check or an end is
    /// also a move.
    public static func heard(for kind: BoardController.Feedback.Kind) -> [BoardSound] {
        switch kind {
        case .pickUp, .hover: []
        case .setDown: [.setDown]
        case .capture: [.capture]
        case .check: [.setDown, .check]
        case .gameOver: [.setDown, .gameOver]
        }
    }
}

/// Plays the sounds away from the main thread. They follow the iPhone's silent switch and never stop other music.
public actor BoardSounds {
    /// The variations of each sound: `set-down-1.wav`, `set-down-2.wav` and so on.
    private let files: [BoardSound: [URL]]
    private var players: [URL: AVAudioPlayer] = [:]
    private var last: [BoardSound: Int] = [:]
    private var ready = false

    /// Without any files it stays silent.
    public init(files: [URL]) {
        self.files = Dictionary(grouping: files.sorted { $0.lastPathComponent < $1.lastPathComponent }) { url in
            BoardSound(rawValue: String(url.deletingPathExtension().lastPathComponent.reversed().drop { $0.isNumber || $0 == "-" }.reversed()))
        }.reduce(into: [:]) { if let sound = $1.key { $0[sound] = $1.value } }
    }

    public nonisolated var isEmpty: Bool { files.isEmpty }

    /// Reads the files beforehand, so that the first move is heard in time.
    public func prepare() {
        guard !ready, !files.isEmpty else { return }
        ready = true
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
        for url in files.values.joined() {
            guard let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            players[url] = player
        }
    }

    public func play(_ sounds: [BoardSound]) {
        prepare()
        for sound in sounds {
            guard let urls = files[sound], let player = players[urls[next(sound)]] else { continue }
            player.currentTime = 0
            player.play()
        }
    }

    /// Any variation but the last one.
    func next(_ sound: BoardSound) -> Int {
        let count = files[sound]?.count ?? 0
        guard count > 1 else { return 0 }
        var index = Int.random(in: 0..<count)
        if let before = last[sound] {
            index = Int.random(in: 0..<count - 1)
            if index >= before { index += 1 }
        }
        last[sound] = index
        return index
    }
}
