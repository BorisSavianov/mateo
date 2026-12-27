#if MATEO_TEST
import Foundation
import Storage

/// An iCloud that never moves, so that the screens can be seen in each state without touching the real one.
struct StillCloud: CloudService {
    struct Engine: CloudEngine {
        func add(_ names: [String]) async {}
        func addZone() async {}
        func send() async throws {}
        func stop() async {}
    }
    let signedIn: CloudAccount

    func account() async -> CloudAccount { signedIn }
    func engine(state: Data?, delegate: any CloudEngineDelegate) async -> any CloudEngine { Engine() }
    func changes(since bookmark: Data?) async throws -> CloudChanges { throw CloudError.retries }
}
#endif
