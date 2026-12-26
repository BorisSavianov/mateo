/// When something was written and on which device, which puts changes from several devices in one order.
public struct Stamp: Sendable, Hashable, Comparable {
    public let milliseconds: Int
    public let device: String

    public init(_ milliseconds: Int, _ device: String) {
        self.milliseconds = milliseconds
        self.device = device
    }

    public static func < (a: Stamp, b: Stamp) -> Bool {
        (a.milliseconds, a.device) < (b.milliseconds, b.device)
    }
}
