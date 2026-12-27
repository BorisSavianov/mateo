/// When to upload this device's key again (D-057): if the other device's key, or the device itself, hasn't
/// appeared after a minute. The key is taken back, and published again after half a minute, which is what
/// brought it across in milestone 2. A plain value, told what happens and when.
public struct KeyUpload: Sendable {
    public static let patience = Duration.seconds(60)
    public static let away = Duration.seconds(30)

    public enum Action: Sendable, Equatable { case withdraw, publish }

    /// When there's something to do next, or nil.
    public private(set) var next: Duration?
    private var isWithdrawn = false

    public init() {}

    /// The device starts looking for the other one. Each search gets a minute of its own.
    public mutating func search(at time: Duration) {
        if !isWithdrawn { next = time + Self.patience }
    }

    /// The other device is here.
    public mutating func appeared() {
        if !isWithdrawn { next = nil }
    }

    public mutating func tick(at time: Duration) -> Action? {
        guard let due = next, time >= due else { return nil }
        if isWithdrawn {
            isWithdrawn = false
            next = nil
            return .publish
        }
        isWithdrawn = true
        next = time + Self.away
        return .withdraw
    }
}
