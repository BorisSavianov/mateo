import Foundation
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// iCloud and the game between your devices. The test version always offers them, the real one once
/// MATEO_DEVICES is YES in Local.xcconfig.
enum DeviceFeatures {
    static let areOffered: Bool = {
        #if MATEO_TEST || MATEO_DEVICES
        true
        #else
        false
        #endif
    }()

    /// A game with a friend over SharePlay. Apple gives the permission for it only to a paid account, as for iCloud.
    static var offersFriends: Bool {
        #if MATEO_TEST
        if TestHooks.callScript != nil { return true }
        #endif
        return areOffered && Bundle.main.infoDictionary?["MateoAccount"] as? String == "icloud"
    }

    /// The container this build may use. Naming one without the permission would close the app.
    static var container: String? { areOffered ? container(in: Bundle.main.infoDictionary) : nil }

    static func container(in info: [String: Any]?) -> String? {
        guard info?["MateoAccount"] as? String == "icloud", let name = info?["MateoICloudContainer"] as? String, !name.isEmpty else { return nil }
        return name
    }

    @MainActor static func registerForPushes() {
        #if os(macOS)
        NSApplication.shared.registerForRemoteNotifications()
        #else
        UIApplication.shared.registerForRemoteNotifications()
        #endif
    }
}
